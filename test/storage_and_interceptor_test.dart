import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:week7_offline_categories_app/core/constants/api_constants.dart';
import 'package:week7_offline_categories_app/core/network/auth_interceptor.dart';
import 'package:week7_offline_categories_app/core/storage/token_storage_service.dart';
import 'package:week7_offline_categories_app/domain/entities/auth_session.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status);
  final int Function(RequestOptions) status;
  final requests = <RequestOptions>[];
  final bodies = <String, List<String>>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (requestStream != null) {
      final body = await utf8.decoder.bind(requestStream).join();
      (bodies[options.path] ??= []).add(body);
    }
    return ResponseBody.fromString('', status(options));
  }

  @override
  void close({bool force = false}) {}
}

const _session = AuthSession(
  accessToken: 'test-old',
  refreshToken: 'test-refresh',
  userEmail: 'student@example.com',
);
const _rotated = AuthSession(
  accessToken: 'test-new',
  refreshToken: 'test-rotated',
  userEmail: 'student@example.com',
);
Options _protected() => Options(extra: {ApiConstants.protectedRequest: true});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late TokenStorageService storage;
  late Dio dio;
  late String container;
  late int expired;
  var containerCounter = 0;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('week6-test');
    container = 'test-${containerCounter++}';
    final box = GetStorage(container, directory.path);
    await box.initStorage;
    storage = TokenStorageService(box);
    dio = Dio(BaseOptions(baseUrl: 'https://example.com'));
    expired = 0;
  });

  tearDown(() async {
    dio.close(force: true);
    await directory.delete(recursive: true);
  });

  void install(Future<AuthSession> Function(String, String) refresh) {
    dio.interceptors.add(
      AuthInterceptor(
        dio,
        storage,
        refresh: refresh,
        onExpired: () => expired++,
      ),
    );
  }

  test('Missing values, session storage, rotation and removal', () async {
    expect(storage.hasSession, isFalse);
    await storage.saveSession(_session);
    expect(storage.userEmail, _session.userEmail);
    expect(storage.accessToken, _session.accessToken);
    expect(storage.refreshToken, _session.refreshToken);
    final file = File.fromUri(directory.uri.resolve('$container.gs'));
    final backup = File.fromUri(directory.uri.resolve('$container.bak'));
    final persisted = jsonDecode(await file.readAsString()) as Map;
    expect(persisted['authSession']['accessToken'], _session.accessToken);
    expect(jsonDecode(await backup.readAsString()), persisted);
    final reopenedName = '$container-reopened';
    await file.copy(
      File.fromUri(directory.uri.resolve('$reopenedName.gs')).path,
    );
    final reopened = GetStorage(reopenedName, directory.path);
    await reopened.initStorage;
    expect(TokenStorageService(reopened).accessToken, _session.accessToken);
    await storage.updateTokens(_rotated.accessToken, _rotated.refreshToken);
    expect(storage.accessToken, _rotated.accessToken);
    expect(storage.refreshToken, _rotated.refreshToken);
    await storage.clear();
    expect(storage.hasSession, isFalse);
    expect(storage.refreshToken, isNull);
    expect(storage.userEmail, isNull);
    expect(jsonDecode(await file.readAsString()), isEmpty);
    expect(jsonDecode(await backup.readAsString()), isEmpty);
  });

  test(
    'Injects only on protected same-origin requests and ignores public 401',
    () async {
      await storage.saveSession(_session);
      final adapter = _Adapter(
        (request) => request.path == '/login' ? 401 : 204,
      );
      dio.httpClientAdapter = adapter;
      install((_, _) async => throw StateError('Unexpected refresh'));
      await dio.get<void>('/api/Categories', options: _protected());
      await expectLater(dio.post<void>('/login'), throwsA(isA<DioException>()));
      await dio.get<void>(
        'https://other.example.com/api/Categories',
        options: _protected(),
      );
      expect(adapter.requests[0].headers['Authorization'], 'Bearer test-old');
      expect(adapter.requests[1].headers['Authorization'], isNull);
      expect(adapter.requests[2].headers['Authorization'], isNull);
      expect(adapter.requests[0].followRedirects, isFalse);
      final wrongSession = _protected();
      wrongSession.extra![ApiConstants.expectedSessionGeneration] =
          storage.generation - 1;
      await expectLater(
        dio.get<void>('/api/Categories', options: wrongSession),
        throwsA(
          isA<DioException>().having(
            (error) => error.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      expect(adapter.requests, hasLength(3));
      expect(storage.hasSession, isTrue);
      expect(expired, 0);
    },
  );

  test(
    'Concurrent 401 responses share refresh and retry each operation once',
    () async {
      await storage.saveSession(_session);
      final adapter = _Adapter(
        (request) =>
            request.headers['Authorization'] == 'Bearer test-new' ? 204 : 401,
      );
      dio.httpClientAdapter = adapter;
      var refreshes = 0;
      final refreshStarted = Completer<void>();
      final result = Completer<AuthSession>();
      install((token, email) {
        refreshes++;
        expect(token, _session.refreshToken);
        expect(email, _session.userEmail);
        if (!refreshStarted.isCompleted) refreshStarted.complete();
        return result.future;
      });
      final combined = Future.wait([
        dio.get<void>('/api/Categories', options: _protected()),
        dio.put<void>(
          '/api/Categories/7',
          data: {'id': 7, 'name': 'Books'},
          queryParameters: {
            'tag': ['a', 'b'],
            'page': 2,
          },
          options: _protected()
            ..headers = {
              'X-Trace': ['first', 'second'],
              'Content-Type': Headers.jsonContentType,
            },
        ),
      ]);
      await refreshStarted.future;
      result.complete(_rotated);
      await combined;
      expect(refreshes, 1);
      expect(adapter.requests, hasLength(4));
      final puts = adapter.requests.where((r) => r.method == 'PUT').toList();
      expect(puts, hasLength(2));
      expect(puts.last.path, puts.first.path);
      expect(puts.last.uri.queryParametersAll, {
        'tag': ['a', 'b'],
        'page': ['2'],
      });
      expect(puts.last.headers['X-Trace'], ['first', 'second']);
      expect(puts.last.contentType, Headers.jsonContentType);
      expect(puts.first.headers['Authorization'], 'Bearer test-old');
      expect(puts.last.headers['Authorization'], 'Bearer test-new');
      const originalBody = {'id': 7, 'name': 'Books'};
      expect(puts.last.data, originalBody);
      expect(adapter.bodies['/api/Categories/7']!.map(jsonDecode), [
        originalBody,
        originalBody,
      ]);
      expect(storage.refreshToken, _rotated.refreshToken);
      expect(expired, 0);
    },
  );

  test(
    'A rejected retry expires the session without a second refresh',
    () async {
      await storage.saveSession(_session);
      final adapter = _Adapter((_) => 401);
      dio.httpClientAdapter = adapter;
      var refreshes = 0;
      install((_, _) async {
        refreshes++;
        return _rotated;
      });
      await expectLater(
        dio.get<void>('/api/Categories', options: _protected()),
        throwsA(
          isA<DioException>().having(
            (error) => error.response?.statusCode,
            'response status',
            401,
          ),
        ),
      );
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests.last.headers['Authorization'], 'Bearer test-new');
      expect(refreshes, 1);
      expect(expired, 1);
      expect(storage.hasSession, isFalse);
    },
  );

  for (final status in [401, 503]) {
    test('Refresh status $status handled without replay', () async {
      await storage.saveSession(_session);
      final adapter = _Adapter((_) => 401);
      dio.httpClientAdapter = adapter;
      install((_, _) async {
        final request = RequestOptions(path: '/refresh');
        throw DioException(
          requestOptions: request,
          response: Response(requestOptions: request, statusCode: status),
        );
      });
      await expectLater(
        dio.get<void>('/api/Categories', options: _protected()),
        throwsA(isA<DioException>()),
      );
      expect(adapter.requests, hasLength(1));
      expect(storage.hasSession, status == 503);
      expect(expired, status == 503 ? 0 : 1);
    });
  }

  test('No refresh token clears the session on a protected 401', () async {
    await storage.saveSession(
      const AuthSession(accessToken: 'test-old', userEmail: ''),
    );
    dio.httpClientAdapter = _Adapter((_) => 401);
    install((_, _) async => throw StateError('Unexpected refresh'));
    await expectLater(
      dio.get<void>('/api/Categories', options: _protected()),
      throwsA(isA<DioException>()),
    );
    expect(storage.hasSession, isFalse);
    expect(expired, 1);
  });

  test('A non-401 mutation failure is returned without replay', () async {
    await storage.saveSession(_session);
    final adapter = _Adapter((_) => 500);
    dio.httpClientAdapter = adapter;
    install((_, _) async => throw StateError('Unexpected refresh'));
    await expectLater(
      dio.delete<void>('/api/Categories/7', options: _protected()),
      throwsA(isA<DioException>()),
    );
    expect(adapter.requests, hasLength(1));
    expect(storage.hasSession, isTrue);
  });
}
