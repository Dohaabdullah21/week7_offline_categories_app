import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week7_offline_categories_app/core/network/api_error_handler.dart';
import 'package:week7_offline_categories_app/core/network/api_exception.dart';
import 'package:week7_offline_categories_app/data/models/auth_model.dart';
import 'package:week7_offline_categories_app/data/models/category_model.dart';
import 'package:week7_offline_categories_app/presentation/widgets/form_validation.dart';

void main() {
  test('Category uses int32 id, nullable name and createAt', () {
    final item = CategoryModel.fromJson({
      'id': 42,
      'name': 'Books',
      'createAt': '2026-01-01T00:00:00Z',
    });
    expect(item.id, 42);
    expect(item.createAt, DateTime.utc(2026));
    expect(CategoryModel.fromJson({'id': 7, 'name': null}).name, isNull);
    expect(CategoryModel.toJson('New', item), {
      'id': 42,
      'name': 'New',
      'createAt': '2026-01-01T00:00:00.000Z',
    });
    expect(CategoryModel.toJson('New'), isNot(contains('id')));
    for (final id in ['42', 42.0, 2147483648]) {
      expect(
        () => CategoryModel.fromJson({'id': id}),
        throwsA(isA<ApiException>()),
      );
    }
  });

  test(
    'Bearer response reads the documented names and accepts nullable refresh',
    () {
      final json = {
        'tokenType': 'Bearer',
        'accessToken': 'test-access',
        'refreshToken': 'test-refresh',
        'expiresIn': 900,
      };
      final session = AuthModel.fromJson(json, 'student@example.com');
      expect(session.accessToken, 'test-access');
      expect(session.refreshToken, 'test-refresh');
      expect(session.userEmail, 'student@example.com');
      expect(
        AuthModel.fromJson({...json, 'refreshToken': null}, '').refreshToken,
        isNull,
      );
      expect(
        () => AuthModel.fromJson({...json, 'accessToken': ''}, ''),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => AuthModel.fromJson({'token': 'wrong-field'}, ''),
        throwsA(isA<ApiException>()),
      );
    },
  );

  test('ProblemDetails extracts typed metadata and validation messages', () {
    final request = RequestOptions(path: '/register');
    final failure = ApiErrorHandler.map(
      DioException(
        type: DioExceptionType.badResponse,
        requestOptions: request,
        response: Response(
          requestOptions: request,
          statusCode: 400,
          data:
              '{"type":"type-uri","title":"Invalid","status":400,"detail":"Check input",'
              '"instance":"/register","errors":{"Email":["Invalid email.",null],"Password":["Too short."]}}',
        ),
      ),
    );
    expect(failure.message, 'Invalid email.\nToo short.');
    expect(failure.problem?.type, 'type-uri');
    expect(failure.problem?.title, 'Invalid');
    expect(failure.problem?.status, 400);
    expect(failure.problem?.detail, 'Check input');
    expect(failure.problem?.instance, '/register');
    expect(failure.problem?.errors['Email'], ['Invalid email.']);
  });

  test(
    'Errors handle null/plain text and do not display infrastructure output',
    () {
      final request = RequestOptions(path: '/api/Categories');
      for (final status in [400, 401, 403, 404, 409, 422, 429, 500, 503]) {
        for (final body in [null, 'debug stack trace', 42]) {
          final error = ApiErrorHandler.map(
            DioException(
              requestOptions: request,
              type: DioExceptionType.badResponse,
              response: Response(
                requestOptions: request,
                statusCode: status,
                data: body,
              ),
            ),
          );
          expect(error.statusCode, status);
          expect(error.message, isNot(contains('stack')));
        }
      }
      for (final type in [
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.cancel,
      ]) {
        expect(
          ApiErrorHandler.map(
            DioException(requestOptions: request, type: type),
          ).message,
          isNotEmpty,
        );
      }
    },
  );

  test('Forms validate email, password confirmation and name limits', () {
    expect(FormValidation.email(' student@example.com '), isNull);
    expect(FormValidation.email('student@'), isNotNull);
    expect(FormValidation.password(''), isNotNull);
    expect(FormValidation.confirmPassword('A', 'a'), isNotNull);
    expect(FormValidation.confirmPassword('A', 'A'), isNull);
    expect(FormValidation.categoryName('   '), isNotNull);
    expect(FormValidation.categoryName('a' * 101), isNotNull);
    expect(FormValidation.categoryName('a' * 100), isNull);
  });
}
