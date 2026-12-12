import 'package:dio/dio.dart';

import '../../core/network/api_error_handler.dart';
import '../../core/network/api_exception.dart';
import '../../core/storage/token_storage_service.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remote, this._storage);

  final AuthRemoteDataSource _remote;
  final TokenStorageService _storage;

  @override
  Future<void> register(String email, String password) async {
    try {
      await _remote.register(email, password);
    } on DioException catch (error) {
      throw ApiErrorHandler.map(error);
    }
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    try {
      final session = await _remote.login(email, password);
      await _storage.saveSession(session);
      return session;
    } on DioException catch (error) {
      final failure = ApiErrorHandler.map(error);
      if (failure.statusCode == 401) {
        throw ApiException(
          'Could not sign in. Check your email and password.',
          statusCode: 401,
          problem: failure.problem,
        );
      }
      throw failure;
    }
  }

  @override
  Future<void> logout() => _storage.clear();
}
