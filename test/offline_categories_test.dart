import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week7_offline_categories_app/core/constants/api_constants.dart';
import 'package:week7_offline_categories_app/core/network/api_exception.dart';
import 'package:week7_offline_categories_app/data/datasources/category_local_source.dart';
import 'package:week7_offline_categories_app/data/datasources/category_remote_data_source.dart';
import 'package:week7_offline_categories_app/data/datasources/drift_category_local_source.dart';
import 'package:week7_offline_categories_app/data/datasources/hive_category_local_source.dart';
import 'package:week7_offline_categories_app/data/datasources/open_category_local_source.dart';
import 'package:week7_offline_categories_app/data/local/drift/app_database.dart';
import 'package:week7_offline_categories_app/data/repositories/category_repository_impl.dart';
import 'package:week7_offline_categories_app/domain/entities/category.dart';
import 'package:week7_offline_categories_app/domain/entities/sync_status.dart';
import 'package:week7_offline_categories_app/main.dart' as app;

Map<String, Object?> server(int id, String name, [String? date]) => {
  'id': id,
  'name': name,
  'createAt': ?date,
};

class FakeApi {
  FakeApi() {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) async {
          requests.add(request);
          final plan = reply;
          if (plan == null) {
            handler.reject(
              DioException(
                requestOptions: request,
                error: StateError('Unexpected request'),
              ),
            );
            return;
          }
          final (status, body) = await plan(request);
          if (status == 0) {
            handler.reject(
              DioException(
                requestOptions: request,
                type: DioExceptionType.receiveTimeout,
              ),
            );
            return;
          }
          final response = Response<dynamic>(
            requestOptions: request,
            statusCode: status,
            data: body,
          );
          if (status >= 400) {
            handler.reject(
              DioException.badResponse(
                statusCode: status,
                requestOptions: request,
                response: response,
              ),
            );
          } else {
            handler.resolve(response);
          }
        },
      ),
    );
  }

  final dio = Dio(BaseOptions(baseUrl: 'https://example.com'));
  final requests = <RequestOptions>[];
  FutureOr<(int, Object?)> Function(RequestOptions)? reply;
  List<String> get methods => requests.map((r) => r.method).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final hive in [false, true]) {
    test(
      '${hive ? 'Hive' : 'Drift'} local contract, rollback metadata and restart',
      () async {
        final directory = await Directory.systemTemp.createTemp('week7-store');
        addTearDown(() => directory.delete(recursive: true));
        var local = await openCategoryLocalSource(hive, directory: directory);
        addTearDown(() => local.close());
        expect(await local.readAll('a'), isEmpty);
        const synced = Category(id: 48, name: 'Confirmed');
        final changed = synced.copyWith(
          name: 'Edited',
          status: SyncStatus.pendingUpdate,
        );
        final deleted = changed.copyWith(status: SyncStatus.pendingDelete);
        await local.save(
          'a',
          LocalCategory(deleted, confirmed: synced, beforeDelete: changed),
        );
        final draft = Category(
          localId: 'local:draft',
          name: 'Draft',
          status: SyncStatus.pendingCreate,
        );
        await local.save('a', LocalCategory(draft));
        await local.save(
          'a',
          const LocalCategory(Category(id: 49, name: 'Hidden'), hidden: true),
        );
        await expectLater(
          local.change('a', (rows) {
            rows.clear();
            throw StateError('Abort transaction');
          }),
          throwsStateError,
        );
        expect(await local.pending('a'), hasLength(2));
        expect(await local.read('b', synced.localId), isNull);
        await local.close();
        local = await openCategoryLocalSource(hive, directory: directory);
        final restored = (await local.read('a', synced.localId))!;
        expect(restored.category.status, SyncStatus.pendingDelete);
        expect(restored.confirmed?.name, 'Confirmed');
        expect(restored.beforeDelete?.name, 'Edited');
        expect((await local.read('a', draft.localId))?.category.id, isNull);
        expect((await local.read('a', 'server:49'))?.hidden, isTrue);
        await local.remove('a', draft.localId);
        expect(await local.read('a', draft.localId), isNull);
        expect(await local.pending('a'), hasLength(1));
      },
    );
  }

  test('Main configuration opens only the selected storage engine', () async {
    final directory = await Directory.systemTemp.createTemp('week7-selection');
    addTearDown(() => directory.delete(recursive: true));
    final local = await openCategoryLocalSource(
      app.useHiveStorage,
      directory: directory,
    );
    addTearDown(() => local.close());
    await local.save(
      'test',
      const LocalCategory(Category(id: 1, name: 'Selected')),
    );
    expect(
      local,
      app.useHiveStorage
          ? isA<HiveCategoryLocalSource>()
          : isA<DriftCategoryLocalSource>(),
    );
    final files = await directory
        .list()
        .map((entity) => entity.uri.pathSegments.last)
        .toList();
    expect(files.any((file) => file.endsWith('.sqlite')), !app.useHiveStorage);
    expect(files.any((file) => file.endsWith('.hive')), app.useHiveStorage);
  });

  for (final hive in [false, true]) {
    test(
      '${hive ? 'Hive' : 'Drift'} reopens an offline outbox and pushes it',
      () async {
        final directory = await Directory.systemTemp.createTemp('week7-outbox');
        addTearDown(() => directory.delete(recursive: true));
        var source = await openCategoryLocalSource(hive, directory: directory);
        addTearDown(() => source.close());
        final api = FakeApi();
        addTearDown(() => api.dio.close(force: true));
        CategoryRepositoryImpl repository() => CategoryRepositoryImpl(
          source,
          CategoryRemoteDataSource(api.dio),
          () => (scope: 'account', generation: 5),
        );
        await repository().addCategory('Persisted offline');
        final draft = (await repository().read()).active.single;
        await repository().updateCategory(draft, 'Persisted edit');
        expect(api.requests, isEmpty);
        await source.close();
        source = await openCategoryLocalSource(hive, directory: directory);
        final restored = (await repository().read()).active.single;
        expect(restored.localId, draft.localId);
        expect(restored.name, 'Persisted edit');
        expect(restored.status, SyncStatus.pendingCreate);
        api.reply = (r) => r.method == 'POST'
            ? (200, server(45, 'Persisted edit'))
            : (200, [server(45, 'Persisted edit')]);
        expect(await repository().sync(), isEmpty);
        expect(api.methods, ['POST', 'GET']);
        expect(
          (await repository().read()).active.single.localId,
          draft.localId,
        );
        expect((await repository().read()).active.single.id, 45);
      },
    );
  }

  group('Offline repository', () {
    late CategoryLocalSource local;
    late FakeApi api;
    late CategorySession? session;
    late CategoryRepositoryImpl repository;

    setUp(() {
      session = (scope: 'a', generation: 1);
      local = DriftCategoryLocalSource(AppDatabase(NativeDatabase.memory()));
      api = FakeApi();
      repository = CategoryRepositoryImpl(
        local,
        CategoryRemoteDataSource(api.dio),
        () => session,
      );
    });

    tearDown(() async {
      api.dio.close(force: true);
      await local.close();
    });

    test(
      'Local create, edit, cancel create, offline edit/delete and statistics',
      () async {
        await local.save(
          'a',
          const LocalCategory(Category(id: 1, name: 'One')),
        );
        await local.save(
          'a',
          const LocalCategory(Category(id: 2, name: 'Two')),
        );
        await local.save(
          'a',
          const LocalCategory(Category(id: 3, name: 'Three')),
        );
        await repository.addCategory(' Draft ');
        final draft = (await repository.read()).active.singleWhere(
          (row) => row.id == null,
        );
        await repository.updateCategory(draft, 'Revised');
        final revised = (await repository.read()).active.singleWhere(
          (row) => row.id == null,
        );
        expect(revised.localId, draft.localId);
        expect(revised.name, 'Revised');
        expect(revised.status, SyncStatus.pendingCreate);
        await repository.deleteCategory(revised);
        await repository.updateCategory(
          const Category(id: 1, name: 'One'),
          'Changed',
        );
        await repository.deleteCategory(const Category(id: 2, name: 'Two'));
        final snapshot = await repository.read();
        expect(snapshot.active.map((row) => row.id), [1, 3]);
        expect(snapshot.active.first.status, SyncStatus.pendingUpdate);
        expect(snapshot.synced, 1);
        expect(snapshot.pending, 2);
        expect(snapshot.pendingDeletes, 1);
        expect(api.requests, isEmpty);
      },
    );

    test(
      'Push then pull assigns server ID, preserves local ID and reconciles removed rows',
      () async {
        await repository.addCategory('Offline');
        final draft = (await repository.read()).active.single;
        await local.save(
          'a',
          const LocalCategory(Category(id: 5, name: 'Will edit')),
        );
        await local.save(
          'a',
          const LocalCategory(Category(id: 6, name: 'Will delete')),
        );
        await local.save(
          'a',
          const LocalCategory(Category(id: 7, name: 'Removed elsewhere')),
        );
        await repository.updateCategory(
          const Category(id: 5, name: 'Will edit'),
          'Changed',
        );
        await repository.deleteCategory(
          const Category(id: 6, name: 'Will delete'),
        );
        api.reply = (r) => switch (r.method) {
          'POST' => (201, server(15, 'Offline', r.data['createAt'] as String)),
          'PUT' => (204, null),
          'DELETE' => (204, null),
          _ => (
            200,
            [
              server(15, 'Offline'),
              server(5, 'Changed'),
              server(8, 'New from server'),
            ],
          ),
        };
        expect(await repository.sync(), isEmpty);
        expect(api.methods.last, 'GET');
        expect(api.methods, unorderedEquals(['POST', 'PUT', 'DELETE', 'GET']));
        final post = api.requests.singleWhere((r) => r.method == 'POST');
        expect((post.data as Map).keys, unorderedEquals(['name', 'createAt']));
        final active = (await repository.read()).active;
        expect(active.map((row) => row.id), unorderedEquals([5, 8, 15]));
        expect(
          active.singleWhere((row) => row.id == 15).localId,
          draft.localId,
        );
        expect((await repository.read()).pending, 0);
      },
    );

    test(
      'Definitive create, edit and delete rejection roll back individual changes',
      () async {
        await repository.addCategory('Rejected draft');
        const edit = Category(id: 2, name: 'Confirmed edit');
        const delete = Category(id: 3, name: 'Confirmed delete');
        await local.save('a', const LocalCategory(edit));
        await local.save('a', const LocalCategory(delete));
        await repository.updateCategory(edit, 'Rejected edit');
        await repository.updateCategory(delete, 'Pending before deletion');
        await repository.deleteCategory(delete);
        api.reply = (r) => switch (r.method) {
          'POST' => (
            422,
            {
              'errors': {
                'name': ['Rejected draft'],
              },
            },
          ),
          'PUT' => (403, null),
          'DELETE' => (403, null),
          _ => (
            200,
            [server(2, 'Confirmed edit'), server(3, 'Confirmed delete')],
          ),
        };
        expect(await repository.sync(), contains('Rejected draft'));
        final result = await repository.read();
        expect(result.active.map((row) => row.name), [
          'Confirmed edit',
          'Pending before deletion',
        ]);
        expect(result.active.last.status, SyncStatus.pendingUpdate);
        expect(result.pending, 1);
        expect(result.pendingDeletes, 0);
      },
    );

    test(
      'Network failure retains a PUT. DELETE 404 reconciles and 429 pauses retry',
      () async {
        const a = Category(id: 1, name: 'One');
        const b = Category(id: 2, name: 'Two');
        await local.save('a', const LocalCategory(a));
        await local.save('a', const LocalCategory(b));
        await repository.updateCategory(a, 'Edited');
        await repository.deleteCategory(b);
        api.reply = (_) => (0, null);
        expect(await repository.sync(), isNotEmpty);
        expect((await repository.read()).pending, 2);
        expect((await repository.read()).active.single.name, 'Edited');
        api.reply = (r) => switch (r.method) {
          'PUT' => (204, null),
          'DELETE' => (404, null),
          _ => (200, [server(1, 'Edited')]),
        };
        expect(await repository.sync(), isEmpty);
        expect((await repository.read()).pending, 0);
        await repository.addCategory('Rate limited');
        api.reply = (_) => (429, null);
        expect(await repository.sync(), isNotEmpty);
        final count = api.requests.length;
        expect(await repository.sync(), isNotEmpty);
        expect(api.requests, hasLength(count));
        final draft = (await repository.read()).active.singleWhere(
          (row) => row.id == null,
        );
        expect(draft.createNeedsReview, isFalse);
      },
    );

    test(
      'Uncertain POST is never blindly repeated and stays pending on pull',
      () async {
        await repository.addCategory('Uncertain');
        api.reply = (r) =>
            r.method == 'POST' ? (503, null) : (200, [server(9, 'Other')]);
        expect(await repository.sync(), isNotEmpty);
        expect(
          (await repository.read()).active.single.createNeedsReview,
          isTrue,
        );
        expect(await repository.sync(), isEmpty);
        expect(api.methods, ['POST', 'GET']);
        final snapshot = await repository.read();
        expect(snapshot.active, hasLength(2));
        expect(snapshot.pending, 1);
        final draft = snapshot.active.singleWhere(
          (row) => row.createNeedsReview,
        );
        await repository.resolveUncertainCreate(draft, retry: true);
        api.reply = (r) => r.method == 'POST'
            ? (200, server(10, 'Uncertain'))
            : (200, [server(9, 'Other'), server(10, 'Uncertain')]);
        expect(await repository.sync(), isEmpty);
        expect((await repository.read()).pending, 0);
      },
    );

    test(
      'Pull during new local writes preserves pending create, update and delete',
      () async {
        const edit = Category(id: 1, name: 'One');
        const delete = Category(id: 2, name: 'Two');
        await local.save('a', const LocalCategory(edit));
        await local.save('a', const LocalCategory(delete));
        final started = Completer<void>();
        final reply = Completer<(int, Object?)>();
        api.reply = (r) {
          started.complete();
          return reply.future;
        };
        final sync = repository.sync();
        await started.future;
        await repository.addCategory('New local');
        await repository.updateCategory(edit, 'Local edit');
        await repository.deleteCategory(delete);
        reply.complete((200, [server(1, 'Stale'), server(2, 'Stale')]));
        await sync;
        final snapshot = await repository.read();
        expect(snapshot.active.map((row) => row.name), [
          'Local edit',
          'New local',
        ]);
        expect(snapshot.pending, 3);
        expect(snapshot.pendingDeletes, 1);
      },
    );

    test('Duplicate or partial GET never evicts valid cached data', () async {
      await local.save(
        'a',
        const LocalCategory(Category(id: 1, name: 'Cached')),
      );
      for (final response in <(int, Object?)>[
        (200, [server(2, 'Duplicate'), server(2, 'Duplicate')]),
        (206, [server(3, 'Partial')]),
      ]) {
        api.reply = (_) => response;
        expect(await repository.sync(), isNotEmpty);
        expect((await repository.read()).active.single.name, 'Cached');
      }
    });

    test(
      'Local-only removal is durable across pulls and does not issue DELETE',
      () async {
        const item = Category(id: 1, name: 'Shared');
        await local.save('a', const LocalCategory(item));
        await repository.removeFromDevice(item);
        api.reply = (_) => (200, [server(1, 'Shared')]);
        await repository.sync();
        await repository.sync();
        expect((await repository.read()).active, isEmpty);
        expect((await repository.read()).pending, 0);
        expect(api.methods, ['GET', 'GET']);
        expect((await local.read('a', item.localId))?.hidden, isTrue);
      },
    );

    test(
      'Concurrent sync shares the POST and account changes isolate data and requests',
      () async {
        await repository.addCategory('A draft');
        final started = Completer<void>();
        final reply = Completer<(int, Object?)>();
        api.reply = (request) {
          expect(request.extra[ApiConstants.expectedSessionGeneration], 1);
          started.complete();
          return reply.future;
        };
        final first = repository.sync();
        final second = repository.sync();
        await started.future;
        session = (scope: 'b', generation: 2);
        expect((await repository.read()).active, isEmpty);
        await repository.addCategory('B draft');
        reply.complete((200, server(18, 'A draft')));
        await Future.wait([first, second]);
        expect(api.methods, ['POST']);
        expect((await repository.read()).active.single.name, 'B draft');
        expect((await local.readAll('a')).values.single.category.id, 18);
        session = null;
        await expectLater(repository.read(), throwsA(isA<ApiException>()));
        await expectLater(repository.sync(), throwsA(isA<ApiException>()));
        expect(api.methods, ['POST']);
      },
    );
  });
}
