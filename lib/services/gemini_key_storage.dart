import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class GeminiKeyStorage {
  Future<String?> read();
  Future<void> write(String? key);
}

class SecureGeminiKeyStorage implements GeminiKeyStorage {
  SecureGeminiKeyStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _keyName = 'gemini_api_key';

  @override
  Future<String?> read() => _storage.read(key: _keyName);

  @override
  Future<void> write(String? key) async {
    if (key == null || key.trim().isEmpty) {
      await _storage.delete(key: _keyName);
    } else {
      await _storage.write(key: _keyName, value: key.trim());
    }
  }
}

class MemoryGeminiKeyStorage implements GeminiKeyStorage {
  String? _key;

  @override
  Future<String?> read() async => _key;

  @override
  Future<void> write(String? key) async {
    _key = key;
  }
}
