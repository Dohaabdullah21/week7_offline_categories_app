import 'package:get/get.dart';

import '../core/middleware/auth_guard_middleware.dart';
import '../presentation/bindings/auth_binding.dart';
import '../presentation/bindings/category_binding.dart';
import '../presentation/views/categories_view.dart';
import '../presentation/views/login_view.dart';
import '../presentation/views/register_view.dart';
import 'app_routes.dart';

abstract final class AppPages {
  static final pages = [
    GetPage(
      name: AppRoutes.login,
      page: LoginView.new,
      binding: AuthBinding(AppRoutes.login),
    ),
    GetPage(
      name: AppRoutes.register,
      page: RegisterView.new,
      binding: AuthBinding(AppRoutes.register),
    ),
    GetPage(
      name: AppRoutes.categories,
      page: CategoriesView.new,
      binding: CategoryBinding(),
      middlewares: [AuthGuardMiddleware()],
    ),
  ];
}
