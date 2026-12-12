import 'dart:io';

import 'package:drift/native.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../local/drift/app_database.dart';
import 'category_local_source.dart';
import 'drift_category_local_source.dart';
import 'hive_category_local_source.dart';

Future<CategoryLocalSource> openCategoryLocalSource(
  bool useHive, {
  Directory? directory,
}) async {
  final target = directory ?? await getApplicationSupportDirectory();
  if (useHive) {
    Hive.init(target.path);
    return HiveCategoryLocalSource(
      await Hive.openBox<String>('week7_categories'),
    );
  }
  final file = File.fromUri(target.uri.resolve('week7_categories.sqlite'));
  return DriftCategoryLocalSource(
    AppDatabase(NativeDatabase.createInBackground(file)),
  );
}
