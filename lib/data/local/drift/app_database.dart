import 'package:drift/drift.dart';

part 'app_database.g.dart';

class CachedCategories extends Table {
  TextColumn get scope => text()();
  TextColumn get localId => text()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {scope, localId};
}

@DriftDatabase(tables: [CachedCategories])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;
}
