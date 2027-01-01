import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over platform secure secret storage (Keychain / Keystore).
///
/// Stores hashed passwords, hashed PINs, and card tokens outside plaintext
/// `SharedPreferences`.
abstract class SecretStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Production implementation backed by `flutter_secure_storage`.
///
/// Falls back to an in-memory map if the platform channel is unavailable
/// (for example in headless Flutter widget tests).
class SecureSecretStorage implements SecretStorage {
  final FlutterSecureStorage _storage;
  final Map<String, String> _fallback = {};

  SecureSecretStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } on MissingPluginException {
      return _fallback[key];
    } on PlatformException {
      return _fallback[key];
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on MissingPluginException {
      _fallback[key] = value;
    } on PlatformException {
      _fallback[key] = value;
    }
  }

  @override
  Future<void> delete(String key) async {
    _fallback.remove(key);
    try {
      await _storage.delete(key: key);
    } on MissingPluginException {
      // Already removed from fallback.
    } on PlatformException {
      // Already removed from fallback.
    }
  }
}

/// Deterministic in-memory [SecretStorage] for unit tests.
class InMemorySecretStorage implements SecretStorage {
  final Map<String, String> _store = {};

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async => _store[key] = value;

  @override
  Future<void> delete(String key) async => _store.remove(key);

  Map<String, String> get debugSnapshot => Map.unmodifiable(_store);
}
