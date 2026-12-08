import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraksi penyimpanan pasangan key-value aman agar mudah diuji tanpa plugin native.
abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Implementasi produksi menggunakan `flutter_secure_storage` (Android Keystore).
class FlutterSecureStorageStore implements SecureKeyValueStore {
  FlutterSecureStorageStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Implementasi memori untuk unit & widget testing.
class InMemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> _store = <String, String>{};

  Map<String, String> get debugSnapshot =>
      Map<String, String>.unmodifiable(_store);

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async {
    _store[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _store.remove(key);
  }
}
