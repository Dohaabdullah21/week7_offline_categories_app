import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'app.dart';
import 'data/datasources/category_local_source.dart';
import 'data/datasources/open_category_local_source.dart';
import 'core/constants/api_constants.dart';
import 'core/storage/token_storage_service.dart';

const bool useHiveStorage = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A rebuilt app pointing at a different origin must not reuse this origin's tokens.
  final origin = Uri.parse(ApiConstants.baseUrl).origin;
  final container = 'categories_${base64Url.encode(utf8.encode(origin))}';
  await GetStorage.init(container);
  Get.put(TokenStorageService(GetStorage(container)), permanent: true);
  Get.put<CategoryLocalSource>(
    await openCategoryLocalSource(useHiveStorage),
    permanent: true,
  );
  runApp(const CategoriesApp());
}
