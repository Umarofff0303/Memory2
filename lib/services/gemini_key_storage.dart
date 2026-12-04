import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Strips accidental whitespace, newlines, and quotes from a pasted API key.
String normalizeApiKey(String? raw) {
  if (raw == null) return '';
  const quoteChars = {'"', "'", '`', '“', '”', '‘', '’'};
  var value = raw.trim();
  while (value.isNotEmpty && quoteChars.contains(value[0])) {
    value = value.substring(1).trimLeft();
  }
  while (value.isNotEmpty && quoteChars.contains(value[value.length - 1])) {
    value = value.substring(0, value.length - 1).trimRight();
  }
  return value.replaceAll(RegExp(r'\s+'), '');
}

abstract interface class GeminiKeyStorage {
  Future<String?> read();
  Future<void> write(String? key);
}

class SecureGeminiKeyStorage implements GeminiKeyStorage {
  SecureGeminiKeyStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(resetOnError: true),
            );

  final FlutterSecureStorage _storage;
  static const _keyName = 'gemini_api_key';

  @override
  Future<String?> read() async {
    try {
      final normalized = normalizeApiKey(await _storage.read(key: _keyName));
      return normalized.isEmpty ? null : normalized;
    } catch (_) {
      try {
        await _storage.delete(key: _keyName);
      } catch (_) {}
      return null;
    }
  }

  @override
  Future<void> write(String? key) async {
    final normalized = normalizeApiKey(key);
    if (normalized.isEmpty) {
      try {
        await _storage.delete(key: _keyName);
      } catch (_) {}
      return;
    }
    try {
      await _storage.write(key: _keyName, value: normalized);
    } catch (_) {
      // Recover from corrupted Android KeyStore entries before retrying.
      try {
        await _storage.delete(key: _keyName);
        await _storage.write(key: _keyName, value: normalized);
      } catch (_) {
        await _storage.deleteAll();
        await _storage.write(key: _keyName, value: normalized);
      }
    }
  }
}

class MemoryGeminiKeyStorage implements GeminiKeyStorage {
  String? _key;

  @override
  Future<String?> read() async => _key;

  @override
  Future<void> write(String? key) async {
    final normalized = normalizeApiKey(key);
    _key = normalized.isEmpty ? null : normalized;
  }
}
