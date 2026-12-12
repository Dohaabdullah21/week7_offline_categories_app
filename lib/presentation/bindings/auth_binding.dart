import 'package:get/get.dart';

import '../controllers/auth_controller.dart';

class AuthBinding extends Bindings {
  AuthBinding(this.route);

  final String route;

  @override
  void dependencies() =>
      Get.lazyPut(() => AuthController(Get.find()), tag: route);
}
