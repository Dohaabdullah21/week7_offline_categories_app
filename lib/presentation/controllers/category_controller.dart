import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/services/network_service.dart';
import '../../core/services/sync_service.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/category_snapshot.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/category_repository.dart';
import '../../routes/app_routes.dart';

class CategoryController extends GetxController {
  CategoryController(
    this._repository,
    this._authRepository,
    this.userEmail,
    this._network,
    this._syncService,
  );

  final CategoryRepository _repository;
  final AuthRepository _authRepository;
  final NetworkService _network;
  final SyncService _syncService;
  final String? userEmail;
  final snapshot = const CategorySnapshot([]).obs;
  List<Category> get categories => snapshot.value.active;
  final initialLoading = true.obs;
  final refreshing = false.obs;
  final submitting = false.obs;
  final signingOut = false.obs;
  final verified = false.obs;
  final error = RxnString();
  final syncError = RxnString();
  final submissionError = RxnString();
  Worker? _connection;
  Future<void>? _runningSync;
  bool _syncAgain = false;
  int _readVersion = 0;

  @override
  void onInit() {
    super.onInit();
    _connection = ever(_network.isOnline, (online) {
      if (online) unawaited(synchronize());
    });
    unawaited(fetchCategories().then((_) => synchronize()));
  }

  @override
  void onClose() {
    _connection?.dispose();
    super.onClose();
  }

  Future<void> fetchCategories() => _load();

  Future<void> refreshCategories() async {
    if (refreshing.value || submitting.value || signingOut.value) return;
    await _load();
    await syncNow();
  }

  Future<void> syncNow() async {
    if (isClosed || signingOut.value) return;
    await _network.check();
    await synchronize();
  }

  Future<void> synchronize({bool localChange = false}) async {
    if (isClosed || signingOut.value || !_network.isOnline.value) return;
    final running = _runningSync;
    if (running != null) {
      if (localChange) _syncAgain = true;
      return running;
    }
    final operation = _syncService.track(() async {
      do {
        _syncAgain = false;
        try {
          final messages = await _repository.sync();
          if (!isClosed && !signingOut.value) {
            syncError.value = messages.isEmpty
                ? null
                : messages.toSet().join('\n');
          }
        } catch (failure) {
          if (!isClosed && !signingOut.value) {
            syncError.value = ApiException.messageFor(failure);
          }
        }
        await _load(force: true);
      } while (_syncAgain &&
          !isClosed &&
          !signingOut.value &&
          _network.isOnline.value);
    });
    _runningSync = operation;
    try {
      await operation;
    } finally {
      _runningSync = null;
    }
  }

  Future<void> _load({bool force = false}) async {
    if (isClosed ||
        signingOut.value ||
        (!force && (refreshing.value || submitting.value))) {
      return;
    }
    final version = ++_readVersion;
    refreshing.value = true;
    error.value = null;
    try {
      final result = await _repository.read();
      if (!isClosed && !signingOut.value && version == _readVersion) {
        snapshot.value = result;
        verified.value = true;
      }
    } catch (failure) {
      if (!isClosed && !signingOut.value && version == _readVersion) {
        error.value = ApiException.messageFor(failure);
      }
    } finally {
      if (!isClosed && version == _readVersion) {
        initialLoading.value = false;
        refreshing.value = false;
      }
    }
  }

  Future<bool> addCategory(String name) =>
      _mutate(() => _repository.addCategory(name.trim()));

  Future<bool> updateCategory(Category category, String name) =>
      _mutate(() => _repository.updateCategory(category, name.trim()));

  Future<bool> deleteCategory(Category category) =>
      _mutate(() => _repository.deleteCategory(category));

  Future<bool> removeFromDevice(Category category) => _mutate(
    () => _repository.removeFromDevice(category),
    synchronizeChange: false,
  );

  Future<bool> resolveUncertainCreate(
    Category category, {
    required bool retry,
  }) =>
      _mutate(() => _repository.resolveUncertainCreate(category, retry: retry));

  Future<bool> _mutate(
    Future<void> Function() action, {
    bool synchronizeChange = true,
  }) async {
    if (isClosed ||
        !verified.value ||
        submitting.value ||
        refreshing.value ||
        signingOut.value) {
      return false;
    }
    submitting.value = true;
    submissionError.value = null;
    try {
      await action();
      await _load(force: true);
      if (synchronizeChange) unawaited(synchronize(localChange: true));
      return !isClosed && !signingOut.value;
    } catch (failure) {
      if (!isClosed) submissionError.value = ApiException.messageFor(failure);
      return false;
    } finally {
      if (!isClosed) submitting.value = false;
    }
  }

  Future<void> logout() async {
    if (signingOut.value) return;
    signingOut.value = true;
    try {
      await _authRepository.logout();
      if (isClosed) return;
      snapshot.value = const CategorySnapshot([]);
      verified.value = false;
      Get.closeAllSnackbars();
      Get.offAllNamed<void>(AppRoutes.login);
      Get.delete<CategoryController>();
    } catch (failure) {
      if (!isClosed) {
        signingOut.value = false;
        Get.snackbar('Sign-out failed', ApiException.messageFor(failure));
      }
    }
  }
}
