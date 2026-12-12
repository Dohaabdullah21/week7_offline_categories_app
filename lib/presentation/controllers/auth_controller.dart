import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../routes/app_routes.dart';

class AuthController extends GetxController {
  AuthController(this._repository);

  final AuthRepository _repository;
  final submitting = false.obs;
  final error = RxnString();

  Future<void> login(String email, String password) => _submit(() async {
    await _repository.login(email.trim(), password);
    if (!isClosed) Get.offAllNamed<void>(AppRoutes.categories);
  });

  Future<void> register(String email, String password) => _submit(() async {
    await _repository.register(email.trim(), password);
    if (!isClosed) {
      Get.offAllNamed<void>(
        AppRoutes.login,
        arguments: 'Account created. Sign in to continue.',
      );
    }
  });

  Future<void> _submit(Future<void> Function() action) async {
    if (submitting.value) return;
    submitting.value = true;
    error.value = null;
    try {
      await action();
    } catch (failure) {
      if (!isClosed) error.value = ApiException.messageFor(failure);
    } finally {
      if (!isClosed) submitting.value = false;
    }
  }
}
