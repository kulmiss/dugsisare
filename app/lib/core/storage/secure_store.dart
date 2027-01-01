import 'package:flutter/foundation.dart' show protected;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The wallet number that paid last on this phone. Removed at sign-out.
const walletNumberKey = 'wallet_number';

/// Small wrapper so tests can use memory instead of the Android keystore.
class SecureStore {
  SecureStore([FlutterSecureStorage? storage])
    : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  Future<String?> read(String key) => _s.read(key: key);
  Future<void> write(String key, String value) async {
    _forget(key);
    try {
      await save(key, value);
    } finally {
      _forget(key); // also what was read while it was being saved
    }
  }

  Future<void> delete(String key) async {
    _forget(key);
    try {
      await remove(key);
    } finally {
      _forget(key);
    }
  }

  @protected
  Future<void> save(String key, String value) =>
      _s.write(key: key, value: value);
  @protected
  Future<void> remove(String key) => _s.delete(key: key);

  static const _tokenKey = 'api_token';
  bool _tokenKnown = false;
  String? _token;
  int _tokenChanges = 0;

  /// Every request to the server needs the token, and the Android keystore is slow on
  /// cheap phones, so it is read once and then kept in memory.
  Future<String?> readToken() async {
    if (_tokenKnown) return _token;
    final before = _tokenChanges;
    final token = await read(_tokenKey);
    // Signed in or out while the keystore was answering: that answer is old.
    if (before != _tokenChanges) return readToken();
    _tokenKnown = true;
    return _token = token;
  }

  /// Any change of the token makes [readToken] ask the keystore again.
  void _forget(String key) {
    if (key != _tokenKey) return;
    _tokenChanges++;
    _tokenKnown = false;
    _token = null;
  }
}

class MemorySecureStore extends SecureStore {
  MemorySecureStore([Map<String, String>? initial])
    : _m = {...?initial},
      super();
  final Map<String, String> _m;
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> save(String key, String value) async => _m[key] = value;
  @override
  Future<void> remove(String key) async => _m.remove(key);
}

final secureStoreProvider = Provider<SecureStore>((ref) => SecureStore());
