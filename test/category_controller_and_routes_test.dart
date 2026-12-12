import 'dart:async';
import 'dart:io';

// Keep the bundled Material library for compatibility with Flutter 3.x.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:week7_offline_categories_app/app.dart';
import 'package:week7_offline_categories_app/core/network/api_exception.dart';
import 'package:week7_offline_categories_app/core/services/network_service.dart';
import 'package:week7_offline_categories_app/core/services/sync_service.dart';
import 'package:week7_offline_categories_app/domain/entities/category_snapshot.dart';
import 'package:week7_offline_categories_app/core/storage/token_storage_service.dart';
import 'package:week7_offline_categories_app/domain/entities/auth_session.dart';
import 'package:week7_offline_categories_app/domain/entities/category.dart';
import 'package:week7_offline_categories_app/domain/repositories/auth_repository.dart';
import 'package:week7_offline_categories_app/domain/repositories/category_repository.dart';
import 'package:week7_offline_categories_app/presentation/controllers/category_controller.dart';
import 'package:week7_offline_categories_app/presentation/views/categories_view.dart';
import 'package:week7_offline_categories_app/presentation/widgets/delete_options_dialog.dart';
import 'package:week7_offline_categories_app/routes/app_routes.dart';

class _Categories implements CategoryRepository {
  Future<List<Category>> Function()? fetch;
  Future<void> Function()? add;
  int fetches = 0;
  int adds = 0;
  int syncs = 0;
  int deletes = 0;
  int deviceRemovals = 0;
  Future<List<String>> Function()? onSync;

  @override
  Future<CategorySnapshot> read() async {
    fetches++;
    return CategorySnapshot(await fetch?.call() ?? []);
  }

  @override
  Future<void> addCategory(String name) async {
    adds++;
    await add?.call();
  }

  @override
  Future<void> updateCategory(Category category, String name) async {}

  @override
  Future<void> deleteCategory(Category category) async => deletes++;

  @override
  Future<void> removeFromDevice(Category category) async => deviceRemovals++;

  @override
  Future<void> resolveUncertainCreate(
    Category category, {
    required bool retry,
  }) async {}

  @override
  Future<List<String>> sync() async {
    syncs++;
    return await onSync?.call() ?? [];
  }
}

class _OfflineNetwork extends NetworkService {
  _OfflineNetwork() : super(monitor: false);

  @override
  Future<bool> check() async => false;
}

class _Auth implements AuthRepository {
  _Auth([this.clear]);
  final Future<void> Function()? clear;
  int registrations = 0;

  @override
  Future<AuthSession> login(String email, String password) async =>
      AuthSession(accessToken: 'test-token', userEmail: email);

  @override
  Future<void> logout() async => await clear?.call();

  @override
  Future<void> register(String email, String password) async {
    registrations++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Get.reset);

  test(
    'Controller preserves data and blocks duplicate writes and reloads',
    () async {
      final repository = _Categories();
      const category = Category(id: 9, name: 'Test');
      final firstLoad = Completer<List<Category>>();
      repository.fetch = () => firstLoad.future;
      final controller = CategoryController(
        repository,
        _Auth(),
        null,
        _OfflineNetwork(),
        SyncService(),
      );
      expect(controller.initialLoading.value, isTrue);
      final loading = controller.fetchCategories();
      await controller.refreshCategories();
      expect(repository.fetches, 1);
      firstLoad.complete([category]);
      await loading;
      expect(controller.categories.single, category);
      expect(controller.verified.value, isTrue);

      repository.fetch = () async => throw const ApiException('Offline');
      await controller.refreshCategories();
      expect(controller.categories.single, category);
      expect(controller.error.value, 'Offline');
      expect(controller.refreshing.value, isFalse);

      final submission = Completer<void>();
      repository.add = () => submission.future;
      final firstAdd = controller.addCategory('New');
      expect(controller.submitting.value, isTrue);
      expect(await controller.addCategory('New'), isFalse);
      submission.complete();
      expect(await firstAdd, isTrue);
      expect(repository.adds, 1);
      expect(repository.fetches, 3);
      expect(controller.submitting.value, isFalse);
      expect(controller.error.value, 'Offline');

      repository.add = () async => throw const ApiException('Invalid name');
      expect(await controller.addCategory('New'), isFalse);
      expect(controller.submissionError.value, 'Invalid name');
      expect(repository.fetches, 3);
    },
  );

  test(
    'Reconnection automatically synchronizes and refreshes the local UI',
    () async {
      final repository = _Categories();
      final network = _OfflineNetwork();
      final syncService = SyncService();
      final started = Completer<void>();
      final release = Completer<List<String>>();
      final refreshed = Completer<void>();
      repository.fetch = () async {
        if (repository.syncs > 0 && !refreshed.isCompleted) {
          refreshed.complete();
        }
        return [const Category(id: 9, name: 'Book')];
      };
      repository.onSync = () {
        started.complete();
        return release.future;
      };
      final controller = Get.put(
        CategoryController(
          repository,
          _Auth(),
          'example@example.com',
          network,
          syncService,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(repository.syncs, 0);
      network.isOnline.value = true;
      await started.future;
      expect(syncService.isSyncing, isTrue);
      release.complete([]);
      await refreshed.future;
      await Future<void>.delayed(Duration.zero);
      expect(repository.syncs, 1);
      expect(controller.categories.single.name, 'Book');
      expect(syncService.isSyncing, isFalse);
      Get.delete<CategoryController>();
      network.isOnline.value = false;
      network.isOnline.value = true;
      await Future<void>.delayed(Duration.zero);
      expect(repository.syncs, 1);
    },
  );

  late Directory directory;
  late TokenStorageService storage;
  var containerCounter = 0;

  Future<void> installStorage({required bool authenticated}) async {
    directory = await Directory.systemTemp.createTemp('week6-widgets');
    addTearDown(() => directory.delete(recursive: true));
    final box = GetStorage('widget-${containerCounter++}', directory.path);
    await box.initStorage;
    storage = TokenStorageService(box);
    if (authenticated) {
      await storage.saveSession(
        const AuthSession(
          accessToken: 'test-token',
          userEmail: 'student@example.com',
        ),
      );
    }
    Get.put(storage, permanent: true);
    Get.put<NetworkService>(_OfflineNetwork(), permanent: true);
  }

  testWidgets(
    'Startup validates stored session, shows loading, retry and empty state',
    (tester) async {
      await tester.runAsync(() => installStorage(authenticated: true));
      final request = Completer<List<Category>>();
      final repository = _Categories()..fetch = () => request.future;
      Get.put<CategoryRepository>(repository, permanent: true);
      await tester.pumpWidget(const CategoriesApp());
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Add category'), findsNothing);
      request.completeError(const ApiException('Could not reach the server.'));
      await tester.pumpAndSettle();
      expect(find.text('Could not reach the server.'), findsOneWidget);
      expect(storage.hasSession, isTrue);
      repository.fetch = () async => [];
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No categories yet'), findsOneWidget);
      expect(find.textContaining('Signed in as'), findsNothing);
      expect(find.textContaining('student@example.com'), findsNothing);
      expect(storage.userEmail, 'student@example.com');
      expect(find.text('Add category'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 320));
      await tester.pumpAndSettle();
      expect(repository.fetches, 3);
    },
  );

  testWidgets('Failed category write keeps the add dialog open', (
    tester,
  ) async {
    await tester.runAsync(() => installStorage(authenticated: true));
    final repository = _Categories()
      ..fetch = (() async => [const Category(id: 6, name: 'Books')])
      ..add = (() async => throw const ApiException('Name already exists.'));
    Get.put<CategoryRepository>(repository, permanent: true);
    await tester.pumpWidget(const CategoriesApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a category name.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Books');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Name already exists.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(repository.adds, 1);
  });

  testWidgets(
    'Logout clears storage and history and rejects protected navigation',
    (tester) async {
      await tester.runAsync(() => installStorage(authenticated: true));
      Get.put<CategoryRepository>(_Categories(), permanent: true);
      Get.put<AuthRepository>(_Auth(storage.clear), permanent: true);
      await tester.pumpWidget(const CategoriesApp());
      await tester.pumpAndSettle();
      final controller = Get.find<CategoryController>();
      final outgoingView = tester.element(find.byType(CategoriesView));
      await tester.runAsync(controller.logout);
      // The outgoing route can rebuild while the login transition is active.
      outgoingView.markNeedsBuild();
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(storage.hasSession, isFalse);
      expect(Get.currentRoute, AppRoutes.login);
      expect(Get.key.currentState!.canPop(), isFalse);
      expect(Get.isRegistered<CategoryController>(), isFalse);
      Get.offAllNamed<void>(AppRoutes.categories);
      await tester.pumpAndSettle();
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Categories'), findsNothing);
    },
  );

  testWidgets('Dual-delete options execute only the selected action', (
    tester,
  ) async {
    await tester.runAsync(() => installStorage(authenticated: true));
    final repository = _Categories()
      ..fetch = (() async => [const Category(id: 6, name: 'Books')]);
    Get.put<CategoryRepository>(repository, permanent: true);
    await tester.pumpWidget(const CategoriesApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('Remove category'), findsOneWidget);
    expect(find.text('Remove locally'), findsOneWidget);
    expect(find.text('Delete permanently'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.deviceRemovals, 0);
    expect(repository.deletes, 0);
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove locally'));
    await tester.pumpAndSettle();
    expect(repository.deviceRemovals, 1);
    expect(repository.deletes, 0);
    Get.closeAllSnackbars();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();
    expect(repository.deviceRemovals, 1);
    expect(repository.deletes, 1);
    Get.closeAllSnackbars();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Delete cards stay equal on a narrow RTL screen with large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const name = 'مشروعات التطبيق Flutter (2026) وتصنيفات الدراسة';
      final controller = CategoryController(
        _Categories(),
        _Auth(),
        null,
        _OfflineNetwork(),
        SyncService(),
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: DeleteOptionsDialog(
              category: const Category(id: 1, name: name),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cards = find.byType(OutlinedButton);
      expect(cards, findsNWidgets(2));
      expect(tester.getSize(cards.first), tester.getSize(cards.last));
      expect(
        tester.getTopLeft(cards.first).dx,
        tester.getTopLeft(cards.last).dx,
      );
      expect(find.textContaining(name), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('Delete permanently'))),
        TextDirection.ltr,
      );
      expect(find.text('Cancel'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Registration validates confirmation and returns to login', (
    tester,
  ) async {
    await tester.runAsync(() => installStorage(authenticated: false));
    Get.put<CategoryRepository>(_Categories(), permanent: true);
    final repository = _Auth();
    Get.put<AuthRepository>(repository, permanent: true);
    await tester.pumpWidget(const CategoriesApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'student@example.com');
    await tester.enterText(fields.at(1), 'Password123!');
    await tester.enterText(fields.at(2), 'Mismatch');
    await tester.ensureVisible(find.text('Register'));
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords must match.'), findsOneWidget);
    expect(repository.registrations, 0);
    await tester.enterText(fields.at(2), 'Password123!');
    await tester.ensureVisible(find.text('Register'));
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    expect(repository.registrations, 1);
    expect(Get.currentRoute, AppRoutes.login);
    expect(find.text('Login'), findsOneWidget);
  });
}
