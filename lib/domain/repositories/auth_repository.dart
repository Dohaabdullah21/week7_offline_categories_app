import '../entities/auth_session.dart';

abstract interface class AuthRepository {
  Future<void> register(String email, String password);
  Future<AuthSession> login(String email, String password);
  Future<void> logout();
}
