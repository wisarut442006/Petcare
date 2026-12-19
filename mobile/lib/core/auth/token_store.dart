import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The access + refresh token pair the server issues at sign-in.
class Tokens {
  const Tokens({required this.access, required this.refresh});
  final String access;
  final String refresh;

  static Tokens? fromSession(Map<String, dynamic> json) {
    final a = json['access_token'], r = json['refresh_token'];
    if (a is! String || r is! String) return null;
    return Tokens(access: a, refresh: r);
  }
}

/// Keeps the tokens in memory for requests and in the platform keystore
/// (Android Keystore / iOS Keychain) between app launches.
/// [TokenStore.memory] keeps them in memory only (tests).
class TokenStore {
  TokenStore(FlutterSecureStorage this._storage);
  TokenStore.memory() : _storage = null;

  final FlutterSecureStorage? _storage;
  Tokens? _current;

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  Tokens? get current => _current;

  Future<Tokens?> load() async {
    final s = _storage;
    if (s == null) return _current;
    try {
      final a = await s.read(key: _accessKey);
      final r = await s.read(key: _refreshKey);
      _current = (a != null && r != null)
          ? Tokens(access: a, refresh: r)
          : null;
    } catch (_) {
      // a keystore that cannot be read (e.g. restored backup) → sign in again
      _current = null;
      await clear();
    }
    return _current;
  }

  Future<void> save(Tokens t) async {
    _current = t;
    await _storage?.write(key: _accessKey, value: t.access);
    await _storage?.write(key: _refreshKey, value: t.refresh);
  }

  Future<void> clear() async {
    _current = null;
    try {
      await _storage?.delete(key: _accessKey);
      await _storage?.delete(key: _refreshKey);
    } catch (_) {}
  }
}

final tokenStoreProvider = Provider<TokenStore>(
  (ref) => TokenStore(const FlutterSecureStorage()),
);
