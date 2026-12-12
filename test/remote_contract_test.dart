import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week7_offline_categories_app/core/constants/api_constants.dart';
import 'package:week7_offline_categories_app/data/datasources/auth_remote_data_source.dart';
import 'package:week7_offline_categories_app/data/datasources/category_remote_data_source.dart';

void main() {
  late Dio dio;
  late List<RequestOptions> requests;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'https://example.com'));
    requests = [];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          requests.add(request);
          final (status, data) = switch ((request.method, request.path)) {
            ('GET', '/api/Categories') => (
              200,
              [
                {'id': 42, 'name': 'Books', 'createAt': '2026-01-01T00:00:00Z'},
              ],
            ),
            ('POST', '/api/Categories') => (201, null),
            ('PUT' || 'DELETE', '/api/Categories/42') => (204, null),
            ('POST', '/register') => (200, null),
            ('POST', '/login' || '/refresh') => (
              200,
              {
                'accessToken': 'test-access',
                'refreshToken': 'test-refresh',
                'expiresIn': 3600,
                'tokenType': 'Bearer',
              },
            ),
            _ => throw StateError('Unexpected request'),
          };
          handler.resolve(
            Response(requestOptions: request, statusCode: status, data: data),
          );
        },
      ),
    );
  });

  tearDown(() => dio.close(force: true));

  test(
    'Category operations use protected routes, IDs and correct body fields',
    () async {
      final remote = CategoryRemoteDataSource(dio);
      final category = (await remote.fetchCategories()).single;
      expect(category.name, 'Books');
      await remote.addCategory('Travel');
      await remote.updateCategory(category, 'School');
      await remote.deleteCategory(category.id!);
      expect(requests.map((request) => request.method), [
        'GET',
        'POST',
        'PUT',
        'DELETE',
      ]);
      expect(
        requests.every((r) => r.extra[ApiConstants.protectedRequest] == true),
        isTrue,
      );
      expect(requests[1].data['name'], 'Travel');
      expect(requests[1].data['createAt'], isA<String>());
      expect(requests[1].data, isNot(contains('id')));
      expect(requests[2].data, {
        'id': 42,
        'name': 'School',
        'createAt': '2026-01-01T00:00:00.000Z',
      });
      expect(requests[3].data, isNull);
    },
  );

  test(
    'Auth requests send only documented fields and explicitly use bearer mode',
    () async {
      final remote = AuthRemoteDataSource(dio);
      const email = 'student@example.com';
      await remote.register(email, 'test-password');
      final login = await remote.login(email, 'test-password');
      final refresh = await remote.refresh(login.refreshToken!, email);
      expect(requests[0].data, {'email': email, 'password': 'test-password'});
      expect(requests[1].data, requests[0].data);
      expect(requests[1].queryParameters, {
        'useCookies': false,
        'useSessionCookies': false,
      });
      expect(requests[2].data, {'refreshToken': 'test-refresh'});
      expect(
        requests.every((r) => r.extra[ApiConstants.protectedRequest] != true),
        isTrue,
      );
      expect(refresh.accessToken, 'test-access');
      expect(refresh.userEmail, email);
    },
  );
}
