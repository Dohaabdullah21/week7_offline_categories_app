import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/auth_session.dart';
import '../constants/api_constants.dart';
import '../storage/token_storage_service.dart';
import 'api_error_handler.dart';
import 'auth_interceptor.dart';

class DioClient {
  DioClient(
    TokenStorageService storage, {
    required Future<AuthSession> Function(String, String) refresh,
    required void Function() onExpired,
  }) : dio = createTransport() {
    dio.interceptors.addAll([
      AuthInterceptor(dio, storage, refresh: refresh, onExpired: onExpired),
      ApiErrorHandler(),
      if (kDebugMode)
        LogInterceptor(
          request: false,
          requestUrl: false,
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          error: false,
          logPrint: (line) {
            if (line == '*** Response ***') debugPrint('API response received');
          },
        ),
    ]);
  }

  final Dio dio;

  static Dio createTransport() => Dio(
    BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 15),
      followRedirects: false,
      headers: {
        Headers.contentTypeHeader: Headers.jsonContentType,
        Headers.acceptHeader: 'application/json, application/problem+json',
      },
    ),
  );
}
