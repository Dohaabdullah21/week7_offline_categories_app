import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'core/services/network_service.dart';
import 'core/services/sync_service.dart';
import 'core/storage/token_storage_service.dart';
import 'core/theme/app_theme.dart';
import 'presentation/bindings/initial_binding.dart';
import 'presentation/widgets/global_connection_banner.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';

class CategoriesApp extends StatelessWidget {
  const CategoriesApp({super.key});

  @override
  Widget build(BuildContext context) => GetMaterialApp(
    title: 'Categories Manager',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    initialBinding: InitialBinding(),
    initialRoute: Get.find<TokenStorageService>().hasSession
        ? AppRoutes.categories
        : AppRoutes.login,
    getPages: AppPages.pages,
    builder: (context, child) => GlobalConnectionBanner(
      network: Get.find<NetworkService>(),
      sync: Get.find<SyncService>(),
      child: child ?? const SizedBox.shrink(),
    ),
  );
}
