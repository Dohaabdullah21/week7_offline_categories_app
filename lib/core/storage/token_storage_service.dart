import 'package:get_storage/get_storage.dart';

import '../../domain/entities/auth_session.dart';

class TokenStorageService {
  TokenStorageService(this._storage);

  final GetStorage _storage;
  static const _key = 'authSession';
  int _generation = 0;

  // Refreshes keep the generation. A new login or logout invalidates old requests.
  int get generation => _generation;

  String? _read(String key) {
    final session = _storage.read<Object?>(_key);
    final value = session is Map ? session[key] : null;
    return value is String && value.trim().isNotEmpty ? value : null;
  }

  String? get accessToken => _read('accessToken');
  String? get refreshToken => _read('refreshToken');
  String? get userEmail => _read('userEmail');
  bool get hasSession => accessToken != null;

  Future<void> saveSession(AuthSession session) {
    if (session.accessToken.trim().isEmpty) {
      throw ArgumentError('An access token is required.');
    }
    _generation++;
    return _write(session);
  }

  Future<void> updateTokens(String access, String? refresh) {
    if (access.trim().isEmpty || !hasSession) {
      throw StateError('Cannot update an invalid session.');
    }
    return _write(
      AuthSession(
        accessToken: access,
        refreshToken: refresh ?? refreshToken,
        userEmail: userEmail ?? '',
      ),
    );
  }

  // One entry keeps the token pair together when the server rotates it.
  Future<void> _write(AuthSession session) async {
    await _storage.write(_key, {
      'accessToken': session.accessToken,
      if (session.refreshToken?.trim().isNotEmpty == true)
        'refreshToken': session.refreshToken,
      'userEmail': session.userEmail,
    });
  }

  Future<void> clear() async {
    _generation++;
    await _storage.remove(_key);
  }
}
