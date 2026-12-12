import 'dart:convert';

import 'package:drift/drift.dart';

import '../local/drift/app_database.dart';
import 'category_local_source.dart';

class DriftCategoryLocalSource extends CategoryLocalSource {
  DriftCategoryLocalSource(this._db);

  final AppDatabase _db;

  @override
  Future<Map<String, LocalCategory>> readAll(String scope) async {
    final rows = await (_db.select(
      _db.cachedCategories,
    )..where((row) => row.scope.equals(scope))).get();
    return {
      for (final row in rows)
        row.localId: LocalCategory.fromJson(
          jsonDecode(row.payload) as Map<String, dynamic>,
        ),
    };
  }

  @override
  Future<void> change(
    String scope,
    void Function(Map<String, LocalCategory>) edit,
  ) => _db.transaction(() async {
    final before = await readAll(scope);
    final after = Map.of(before);
    edit(after);
    await _db.batch((batch) {
      for (final key in before.keys.where((key) => !after.containsKey(key))) {
        batch.deleteWhere(
          _db.cachedCategories,
          (row) => row.scope.equals(scope) & row.localId.equals(key),
        );
      }
      batch.insertAllOnConflictUpdate(_db.cachedCategories, [
        for (final entry in after.entries)
          if (!identical(entry.value, before[entry.key]))
            CachedCategoriesCompanion.insert(
              scope: scope,
              localId: entry.key,
              payload: jsonEncode(entry.value.toJson()),
            ),
      ]);
    });
  });

  @override
  Future<void> close() => _db.close();
}
