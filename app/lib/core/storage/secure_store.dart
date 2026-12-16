import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small wrapper so tests can use memory instead of the Android keystore.
class SecureStore {
  SecureStore([FlutterSecureStorage? storage])
    : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  Future<String?> read(String key) => _s.read(key: key);
  Future<void> write(String key, String value) =>
      _s.write(key: key, value: value);
  Future<void> delete(String key) => _s.delete(key: key);

  Future<String?> readToken() => read('api_token');
}

class MemorySecureStore extends SecureStore {
  MemorySecureStore([Map<String, String>? initial])
    : _m = {...?initial},
      super();
  final Map<String, String> _m;
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
  @override
  Future<void> delete(String key) async => _m.remove(key);
}

final secureStoreProvider = Provider<SecureStore>((ref) => SecureStore());
