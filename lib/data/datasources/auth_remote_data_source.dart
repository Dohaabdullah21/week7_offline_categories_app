import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';
import '../../domain/entities/auth_session.dart';
import '../models/auth_model.dart';

class AuthRemoteDataSource {
  AuthRemoteDataSource(this._dio);

  final Dio _dio;

  Future<void> register(String email, String password) async {
    await _dio.post<void>(
      ApiConstants.register,
      data: {'email': email, 'password': password},
    );
  }

  Future<AuthSession> login(String email, String password) async {
    final response = await _dio.post<Object?>(
      ApiConstants.login,
      queryParameters: {'useCookies': false, 'useSessionCookies': false},
      data: {'email': email, 'password': password},
    );
    return AuthModel.fromJson(response.data, email);
  }

  // The refresh transport has no auth interceptor, so a rejected refresh cannot recurse.
  Future<AuthSession> refresh(String token, String email) async {
    final response = await _dio.post<Object?>(
      ApiConstants.refresh,
      data: {'refreshToken': token},
    );
    return AuthModel.fromJson(response.data, email);
  }
}
