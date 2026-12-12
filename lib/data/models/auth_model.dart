import '../../core/network/api_exception.dart';
import '../../domain/entities/auth_session.dart';

abstract final class AuthModel {
  static AuthSession fromJson(Object? json, String email) {
    if (json is! Map) throw ApiException.invalidResponse;
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    final type = json['tokenType'];
    final expiresIn = json['expiresIn'];
    if (access is! String ||
        access.trim().isEmpty ||
        (refresh != null && refresh is! String) ||
        (type != null && (type is! String || type.toLowerCase() != 'bearer')) ||
        expiresIn is! int ||
        expiresIn <= 0) {
      throw ApiException.invalidResponse;
    }
    return AuthSession(
      accessToken: access,
      refreshToken: refresh is String && refresh.trim().isNotEmpty
          ? refresh
          : null,
      userEmail: email,
    );
  }
}
