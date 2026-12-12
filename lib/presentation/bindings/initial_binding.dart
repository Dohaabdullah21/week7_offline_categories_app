import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/services/network_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/storage/token_storage_service.dart';
import '../../data/datasources/auth_remote_data_source.dart';
import '../../data/datasources/category_local_source.dart';
import '../../data/datasources/category_remote_data_source.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/repositories/category_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/category_repository.dart';
import '../../routes/app_routes.dart';
import '../controllers/category_controller.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<NetworkService>()) {
      Get.put(NetworkService(), permanent: true);
    }
    Get.put(SyncService(), permanent: true);
    final storage = Get.find<TokenStorageService>();
    final refresh = AuthRemoteDataSource(DioClient.createTransport());
    final client = Get.put(
      DioClient(
        storage,
        refresh: refresh.refresh,
        onExpired: () {
          Get.closeAllSnackbars();
          Get.offAllNamed<void>(AppRoutes.login);
          Get.delete<CategoryController>();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (Get.currentRoute == AppRoutes.login) {
              Get.snackbar('Session expired', 'Please sign in again.');
            }
          });
        },
      ),
      permanent: true,
    );
    Get.lazyPut<AuthRepository>(
      () => AuthRepositoryImpl(AuthRemoteDataSource(client.dio), storage),
      fenix: true,
    );
    if (Get.isRegistered<CategoryRepository>()) return;
    Get.put<CategoryRepository>(
      CategoryRepositoryImpl(
        Get.find<CategoryLocalSource>(),
        CategoryRemoteDataSource(client.dio),
        () {
          final email = storage.userEmail?.trim().toLowerCase();
          if (!storage.hasSession || email == null || email.isEmpty) {
            return null;
          }
          return (
            scope: '${Uri.parse(ApiConstants.baseUrl).origin}|$email',
            generation: storage.generation,
          );
        },
      ),
      permanent: true,
    );
  }
}
