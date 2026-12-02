import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/study_models.dart';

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

  static final Uri _endpoint = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/models/'
    'gemini-3.5-flash-lite:generateContent',
  );

  static const Duration _timeout = Duration(seconds: 15);
  static const int _maxRetries = 2;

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
      maxOutputTokens: 600,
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
      maxOutputTokens: 180,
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
    for (var attempt = 0; attempt <= _maxRetries; attempt++) {
      _checkCancelled(controller);
      final client = _clientFactory();
      controller._attach(client);
      try {
        final response = await client
            .post(
              _endpoint,
              headers: <String, String>{
                'Content-Type': 'application/json',
                'x-goog-api-key': apiKey.trim(),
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
          return _readAnswer(response.body);
        }
        if (_shouldRetry(response.statusCode) && attempt < _maxRetries) {
          await _backoff(attempt, controller);
          continue;
        }
        throw GeminiApiException(
          _messageForStatus(response.statusCode, response.body),
        );
      } on GeminiRequestCancelled {
        rethrow;
      } on TimeoutException {
        if (controller.isCancelled) throw const GeminiRequestCancelled();
        if (attempt < _maxRetries) {
          await _backoff(attempt, controller);
          continue;
        }
        throw const GeminiApiException(
            'Gemini javobi 15 soniyada kelmadi. Yana urinib ko‘ring.');
      } on SocketException {
        if (controller.isCancelled) throw const GeminiRequestCancelled();
        if (attempt < _maxRetries) {
          await _backoff(attempt, controller);
          continue;
        }
        throw const GeminiApiException(
            'Internet ulanmagan. Mahalliy o‘qish funksiyalari ishlashda davom etadi.');
      } on http.ClientException {
        if (controller.isCancelled) throw const GeminiRequestCancelled();
        if (attempt < _maxRetries) {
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
    throw const GeminiApiException('Gemini vaqtincha javob bermayapti.');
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

  String _messageForStatus(int statusCode, String body) {
    final serverMessage = _extractErrorMessage(body);
    final lower = (serverMessage ?? '').toLowerCase();
    if (statusCode == 401 ||
        statusCode == 403 ||
        (statusCode == 400 &&
            (lower.isEmpty ||
                lower.contains('api key') ||
                lower.contains('api_key') ||
                lower.contains('permission')))) {
      return 'API key yaroqsiz yoki Gemini API uchun ruxsat yo‘q. Settings’dan kalitni tekshiring.';
    }
    return switch (statusCode) {
      400 => 'Gemini so‘rovida xatolik (400): $serverMessage',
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

  String _readAnswer(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody) as Map<String, dynamic>;
      final candidates =
          decoded['candidates'] as List<dynamic>? ?? const <dynamic>[];
      if (candidates.isEmpty) {
        throw const GeminiApiException(
            'AI javob yaratolmadi. Boshqa so‘zlar bilan qayta urinib ko‘ring.');
      }
      final content = candidates.first['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>? ?? const <dynamic>[];
      final answer = parts
          .whereType<Map<String, dynamic>>()
          .map((part) => part['text'])
          .whereType<String>()
          .join('\n')
          .trim();
      if (answer.isEmpty) {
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
