import 'package:dio/dio.dart';

import '../../domain/entities/auth_session.dart';
import '../constants/api_constants.dart';
import '../storage/token_storage_service.dart';
import 'api_exception.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor(
    this._dio,
    this._storage, {
    required Future<AuthSession> Function(String, String) refresh,
    required void Function() onExpired,
  }) : _refresh = refresh,
       _onExpired = onExpired,
       _origin = Uri.parse(_dio.options.baseUrl).origin;

  static const _retried = 'authRetried';
  static const _generation = 'authGeneration';
  static const _sentToken = 'authSentToken';
  final Dio _dio;
  final TokenStorageService _storage;
  final Future<AuthSession> Function(String, String) _refresh;
  final void Function() _onExpired;
  final String _origin;
  Future<void>? _inFlight;
  int? _refreshGeneration;

  bool _protected(RequestOptions request) =>
      request.extra[ApiConstants.protectedRequest] == true &&
      request.uri.origin == _origin;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Dio's header map is case insensitive. Single-key removal keeps its
    // index valid on Dart SDKs affected by dart-lang/sdk#64217.
    options.headers.remove('Authorization');
    if (_protected(options)) {
      options.followRedirects = false;
      final generation = _storage.generation;
      final expected = options.extra[ApiConstants.expectedSessionGeneration];
      if ((expected != null &&
              (expected != generation || !_storage.hasSession)) ||
          (options.extra[_retried] == true &&
              options.extra[_generation] != generation)) {
        handler.reject(
          DioException(requestOptions: options, type: DioExceptionType.cancel),
        );
        return;
      }
      options.extra[_generation] = generation;
      final token = _storage.accessToken;
      options.extra[_sentToken] = token;
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final generation = request.extra[_generation];
    final sentToken = request.extra[_sentToken];
    if (err.response?.statusCode != 401 ||
        !_protected(request) ||
        generation is! int ||
        generation != _storage.generation ||
        sentToken is! String) {
      handler.next(err);
      return;
    }

    try {
      if (request.extra[_retried] == true) {
        if (_storage.accessToken == sentToken) await _expire(generation);
        handler.next(err);
        return;
      }
      // Join a refresh until its storage write completes, even if its new
      // token is already visible in memory.
      if (_storage.accessToken == sentToken ||
          (_inFlight != null && _refreshGeneration == generation)) {
        await _refreshOnce(generation);
      }
      if (_storage.generation != generation || !_storage.hasSession) {
        handler.next(err);
        return;
      }
      final response = await _dio.fetch<dynamic>(
        request.copyWith(
          headers: <String, dynamic>{...request.headers},
          queryParameters: <String, dynamic>{...request.queryParameters},
          extra: {...request.extra, _retried: true},
        ),
      );
      handler.resolve(response);
    } on DioException catch (failure) {
      handler.next(failure);
    } catch (_) {
      handler.next(err);
    }
  }

  Future<void> _refreshOnce(int generation) async {
    final existing = _inFlight;
    if (existing != null && _refreshGeneration == generation) return existing;
    final operation = _rotate(generation);
    _inFlight = operation;
    _refreshGeneration = generation;
    try {
      await operation;
    } finally {
      if (identical(_inFlight, operation)) _inFlight = null;
    }
  }

  Future<void> _rotate(int generation) async {
    final refreshToken = _storage.refreshToken;
    if (refreshToken == null) {
      await _expire(generation);
      return;
    }
    try {
      final session = await _refresh(refreshToken, _storage.userEmail ?? '');
      if (_storage.generation == generation) {
        await _storage.updateTokens(session.accessToken, session.refreshToken);
      }
    } on DioException catch (error) {
      // Preserve sessions when refresh cannot run because the server or network is down.
      if (const {400, 401, 403}.contains(error.response?.statusCode)) {
        await _expire(generation);
        return;
      }
      rethrow;
    } on ApiException {
      await _expire(generation);
    }
  }

  Future<void> _expire(int generation) async {
    if (_storage.generation != generation) return;
    try {
      await _storage.clear();
    } finally {
      if (_storage.generation == generation + 1) _onExpired();
    }
  }
}
