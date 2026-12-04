import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/study_models.dart';
import 'gemini_key_storage.dart';

class GeminiRequestController {
  bool _cancelled = false;
  http.Client? _client;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
    _client?.close();
  }

  void _attach(http.Client client) {
    _client = client;
    if (_cancelled) client.close();
  }

  void _detach(http.Client client) {
    if (identical(_client, client)) _client = null;
  }
}

class GeminiApiException implements Exception {
  const GeminiApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class GeminiRequestCancelled implements Exception {
  const GeminiRequestCancelled();
}

class GeminiApiService {
  GeminiApiService({http.Client Function()? clientFactory})
      : _clientFactory = clientFactory ?? http.Client.new;

  final http.Client Function() _clientFactory;

  static const String defaultModel = 'gemini-3.5-flash-lite';
  static const List<String> fallbackModels = <String>[
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-flash-latest',
    'gemini-2.5-flash',
  ];

  String _activeModel = defaultModel;
  String get activeModel => _activeModel;

  Uri _endpointFor(String model) => Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/'
        '$model:generateContent',
      );

  static const Duration _timeout = Duration(seconds: 20);
  static const int _maxRetries = 2;

  /// Verifies that [apiKey] works and returns the active Gemini model name.
  Future<String> testApiKey(
    String apiKey, {
    GeminiRequestController? controller,
  }) async {
    await _generate(
      apiKey: apiKey,
      contents: const <Map<String, Object>>[
        <String, Object>{
          'role': 'user',
          'parts': <Map<String, String>>[
            <String, String>{'text': 'Reply with exactly: OK'},
          ],
        },
      ],
      systemInstruction: 'Reply concisely.',
      maxOutputTokens: 256,
      controller: controller ?? GeminiRequestController(),
    );
    return _activeModel;
  }

  Future<String> chatReply({
    required String apiKey,
    required String prompt,
    required List<AiChatMessage> history,
    required GeminiRequestController controller,
  }) {
    final recent = history.length > 24
        ? history.sublist(history.length - 24)
        : history;
    final contents = <Map<String, Object>>[];
    for (final message in recent) {
      final text = message.text.trim();
      if (text.isEmpty) continue;
      // Gemini multi-turn history must begin with a user turn.
      if (contents.isEmpty && message.role != 'user') continue;
      contents.add(<String, Object>{
        'role': message.role,
        'parts': <Map<String, String>>[
          <String, String>{'text': text},
        ],
      });
    }
    contents.add(<String, Object>{
      'role': 'user',
      'parts': <Map<String, String>>[
        <String, String>{'text': prompt}
      ],
    });
    return _generate(
      apiKey: apiKey,
      contents: contents,
      systemInstruction:
          'You are a friendly offline-first study assistant. Answer clearly in Uzbek unless the student asks for another language. Help with studying and explain vocabulary in simple terms.',
      maxOutputTokens: 2048,
      controller: controller,
    );
  }

  Future<String> memorySentence({
    required String apiKey,
    required String words,
    required GeminiRequestController controller,
  }) {
    final prompt =
        '''Write one short, vivid, easy-to-remember sentence in Uzbek that naturally includes every supplied word exactly as written. Keep the supplied words unchanged. Return only the sentence, without a heading or explanation.

Words: $words''';
    return _generate(
      apiKey: apiKey,
      contents: <Map<String, Object>>[
        <String, Object>{
          'role': 'user',
          'parts': <Map<String, String>>[
            <String, String>{'text': prompt}
          ],
        },
      ],
      systemInstruction:
          'You create short Uzbek memory sentences for vocabulary learners. Keep the input words exactly as provided and make the sentence concrete and easy to picture.',
      maxOutputTokens: 1024,
      controller: controller,
    );
  }

  Future<String> _generate({
    required String apiKey,
    required List<Map<String, Object>> contents,
    required String systemInstruction,
    required int maxOutputTokens,
    required GeminiRequestController controller,
  }) async {
    _checkCancelled(controller);
    final cleanKey = normalizeApiKey(apiKey);
    if (cleanKey.isEmpty) {
      throw const GeminiApiException(
        'Gemini API kaliti kiritilmagan. Settings bo‘limidan kalitni kiriting.',
      );
    }

    final modelsToTry = <String>[
      _activeModel,
      for (final model in fallbackModels)
        if (model != _activeModel) model,
    ];

    GeminiApiException? lastError;
    for (var modelIndex = 0; modelIndex < modelsToTry.length; modelIndex++) {
      final model = modelsToTry[modelIndex];
      final endpoint = _endpointFor(model);
      final maxAttempts = modelIndex == 0 ? _maxRetries + 1 : 1;

      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        _checkCancelled(controller);
        final client = _clientFactory();
        controller._attach(client);
        try {
          final response = await client
              .post(
                endpoint,
                headers: <String, String>{
                  'Content-Type': 'application/json',
                  'x-goog-api-key': cleanKey,
                },
                body: jsonEncode(<String, Object>{
                  'systemInstruction': <String, Object>{
                    'parts': <Map<String, String>>[
                      <String, String>{'text': systemInstruction},
                    ],
                  },
                  'contents': contents,
                  'generationConfig': <String, int>{
                    'maxOutputTokens': maxOutputTokens,
                  },
                }),
              )
              .timeout(_timeout);
          _checkCancelled(controller);
          if (response.statusCode >= 200 && response.statusCode < 300) {
            _activeModel = model;
            return _readAnswer(response.body);
          }
          if (_isAuthError(response.statusCode, response.body)) {
            throw GeminiApiException(
              _messageForStatus(response.statusCode, response.body),
            );
          }
          if (_isModelUnavailableError(response.statusCode, response.body)) {
            lastError = GeminiApiException(
              _messageForStatus(response.statusCode, response.body),
            );
            break;
          }
          if (_shouldRetry(response.statusCode) && attempt + 1 < maxAttempts) {
            await _backoff(attempt, controller);
            continue;
          }
          final err = GeminiApiException(
            _messageForStatus(response.statusCode, response.body),
          );
          if ((response.statusCode == 429 || response.statusCode >= 500) &&
              modelIndex + 1 < modelsToTry.length) {
            lastError = err;
            break;
          }
          throw err;
        } on GeminiRequestCancelled {
          rethrow;
        } on GeminiApiException {
          rethrow;
        } on TimeoutException {
          if (controller.isCancelled) throw const GeminiRequestCancelled();
          if (attempt + 1 < maxAttempts) {
            await _backoff(attempt, controller);
            continue;
          }
          throw const GeminiApiException(
              'Gemini javobi 20 soniyada kelmadi. Yana urinib ko‘ring.');
        } on SocketException {
          if (controller.isCancelled) throw const GeminiRequestCancelled();
          if (attempt + 1 < maxAttempts) {
            await _backoff(attempt, controller);
            continue;
          }
          throw const GeminiApiException(
              'Internet ulanmagan. Mahalliy o‘qish funksiyalari ishlashda davom etadi.');
        } on http.ClientException {
          if (controller.isCancelled) throw const GeminiRequestCancelled();
          if (attempt + 1 < maxAttempts) {
            await _backoff(attempt, controller);
            continue;
          }
          throw const GeminiApiException(
              'Gemini bilan ulanish uzildi. Internetni tekshirib, qayta urinib ko‘ring.');
        } finally {
          controller._detach(client);
          client.close();
        }
      }
    }
    throw lastError ??
        const GeminiApiException('Gemini vaqtincha javob bermayapti.');
  }

  bool _shouldRetry(int statusCode) =>
      statusCode == 408 || statusCode == 429 || statusCode >= 500;

  Future<void> _backoff(int attempt, GeminiRequestController controller) async {
    await Future<void>.delayed(Duration(milliseconds: 600 * (attempt + 1)));
    _checkCancelled(controller);
  }

  void _checkCancelled(GeminiRequestController controller) {
    if (controller.isCancelled) throw const GeminiRequestCancelled();
  }

  bool _isAuthError(int statusCode, String body) {
    if (statusCode == 401 || statusCode == 403) return true;
    if (statusCode != 400) return false;
    final lower = (_extractErrorMessage(body) ?? '').toLowerCase();
    final reason = (_extractErrorReason(body) ?? '').toLowerCase();
    return reason.contains('api_key') ||
        lower.isEmpty ||
        lower.contains('api key') ||
        lower.contains('api_key') ||
        lower.contains('permission');
  }

  bool _isModelUnavailableError(int statusCode, String body) {
    if (_isAuthError(statusCode, body)) return false;
    final lower = (_extractErrorMessage(body) ?? '').toLowerCase();
    return statusCode == 404 ||
        lower.contains('no longer available') ||
        lower.contains('is not found') ||
        lower.contains('not found for api version') ||
        lower.contains('not supported for generatecontent') ||
        lower.contains('deprecated') ||
        lower.contains('unknown model');
  }

  String _messageForStatus(int statusCode, String body) {
    final serverMessage = _extractErrorMessage(body);
    if (_isAuthError(statusCode, body)) {
      return 'API key yaroqsiz yoki Gemini API uchun ruxsat yo‘q ($statusCode). Settings’dan kalitni tekshiring.';
    }
    return switch (statusCode) {
      400 => 'Gemini so‘rovida xatolik (400): $serverMessage',
      404 => serverMessage != null
          ? 'Tanlangan Gemini modeli topilmadi (404): $serverMessage'
          : 'Tanlangan Gemini modeli topilmadi (404).',
      429 => 'Gemini so‘rov limiti tugadi. Birozdan keyin qayta urinib ko‘ring.',
      408 => 'Gemini javobi kechikdi. Qayta urinib ko‘ring.',
      >= 500 => 'Gemini xizmati band. Birozdan keyin qayta urinib ko‘ring.',
      _ => serverMessage != null
          ? 'Gemini xatosi (HTTP $statusCode): $serverMessage'
          : 'Gemini so‘rovi bajarilmadi (HTTP $statusCode).',
    };
  }

  String? _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic> && error['message'] != null) {
          final msg = error['message'].toString().trim();
          if (msg.isNotEmpty) return msg;
        }
      }
    } on FormatException {
      // Ignore non-JSON error bodies.
    }
    return null;
  }

  String? _extractErrorReason(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          final details = error['details'];
          if (details is List) {
            for (final item in details) {
              if (item is Map<String, dynamic> && item['reason'] != null) {
                final reason = item['reason'].toString().trim();
                if (reason.isNotEmpty) return reason;
              }
            }
          }
          if (error['status'] != null) {
            return error['status'].toString().trim();
          }
        }
      }
    } on FormatException {
      // Ignore non-JSON error bodies.
    }
    return null;
  }

  String _readAnswer(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody) as Map<String, dynamic>;
      final promptFeedback =
          decoded['promptFeedback'] as Map<String, dynamic>?;
      final blockReason = promptFeedback?['blockReason']?.toString();
      if (blockReason != null && blockReason.isNotEmpty) {
        throw GeminiApiException(
          'AI bu so‘rovga javob bera olmadi ($blockReason). Boshqa so‘zlar bilan urinib ko‘ring.',
        );
      }

      final candidates =
          decoded['candidates'] as List<dynamic>? ?? const <dynamic>[];
      if (candidates.isEmpty) {
        throw const GeminiApiException(
            'AI javob yaratolmadi. Boshqa so‘zlar bilan qayta urinib ko‘ring.');
      }
      final first = candidates.first as Map<String, dynamic>;
      final finishReason = first['finishReason']?.toString() ?? '';
      final content = first['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>? ?? const <dynamic>[];
      final answer = parts
          .whereType<Map<String, dynamic>>()
          .where((part) => part['thought'] != true)
          .map((part) => part['text'])
          .whereType<String>()
          .join('\n')
          .trim();
      if (answer.isEmpty) {
        if (finishReason == 'SAFETY' || finishReason == 'RECITATION') {
          throw GeminiApiException(
            'AI javobi cheklandi ($finishReason). Boshqa so‘zlar bilan urinib ko‘ring.',
          );
        }
        if (finishReason == 'MAX_TOKENS') {
          throw const GeminiApiException(
              'AI javobi juda uzun chiqdi. Qisqaroq so‘rov bilan qayta urinib ko‘ring.');
        }
        throw const GeminiApiException(
            'AI bo‘sh javob qaytardi. Qayta urinib ko‘ring.');
      }
      return answer;
    } on GeminiApiException {
      rethrow;
    } on FormatException {
      throw const GeminiApiException('Gemini javobini o‘qib bo‘lmadi.');
    } on TypeError {
      throw const GeminiApiException('Gemini javobining formati noto‘g‘ri.');
    }
  }
}
