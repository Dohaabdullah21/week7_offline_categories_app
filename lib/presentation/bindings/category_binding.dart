import 'package:get/get.dart';

import '../../core/storage/token_storage_service.dart';
import '../controllers/category_controller.dart';

class CategoryBinding extends Bindings {
  @override
  void dependencies() => Get.lazyPut(
    () => CategoryController(
      Get.find(),
      Get.find(),
      Get.find<TokenStorageService>().userEmail,
      Get.find(),
      Get.find(),
    ),
  );
}
