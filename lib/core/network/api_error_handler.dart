import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import 'api_exception.dart';

class ApiErrorHandler extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    handler.next(err.copyWith(error: map(err)));
  }

  static ApiException map(DioException error) {
    final existing = error.error;
    if (existing is ApiException) return existing;
    final status = error.response?.statusCode;
    if (status != null && status >= 400) {
      final problem = _problem(error.response?.data);
      final validation = problem?.errors.values
          .expand((messages) => messages)
          .join('\n');
      final message = switch (status) {
        400 || 409 || 422 =>
          validation != null && validation.isNotEmpty
              ? validation
              : problem?.detail ??
                    problem?.title ??
                    (status == 409
                        ? 'This change conflicts with existing data.'
                        : 'Please check the information you entered.'),
        401 => 'Your credentials or session could not be verified.',
        403 => 'You do not have permission to do this.',
        404 => 'The requested item could not be found.',
        429 => 'Too many requests. Please try again shortly.',
        >= 500 => 'The server is temporarily unavailable. Please try again.',
        _ => 'The request could not be completed.',
      };
      return ApiException(message, statusCode: status, problem: problem);
    }
    final message = switch (error.type) {
      DioExceptionType.connectionTimeout =>
        'Connecting to the server took too long.',
      DioExceptionType.sendTimeout => 'Sending the request took too long.',
      DioExceptionType.receiveTimeout => 'The server took too long to respond.',
      DioExceptionType.connectionError =>
        'Cannot reach the server. Check your internet connection.',
      DioExceptionType.cancel => 'The request was canceled.',
      DioExceptionType.badCertificate =>
        'The server certificate could not be verified.',
      DioExceptionType.unknown when existing is SocketException =>
        'Cannot reach the server. Check your internet connection.',
      DioExceptionType.unknown when existing is FormatException =>
        ApiException.invalidResponse.message,
      _ => 'The request could not be completed. Please try again.',
    };
    return ApiException(message, statusCode: status);
  }

  static ProblemDetails? _problem(Object? body) {
    if (body is String) {
      try {
        body = jsonDecode(body);
      } on FormatException {
        return null;
      }
    }
    return body is Map ? ProblemDetails.fromJson(body) : null;
  }
}
