import 'dart:convert';

import 'package:hive/hive.dart';

import 'category_local_source.dart';

class HiveCategoryLocalSource extends CategoryLocalSource {
  HiveCategoryLocalSource(this._box);

  final Box<String> _box;
  Future<void> _writes = Future<void>.value();

  Map<String, LocalCategory> _read(String scope) {
    final value = _box.get(scope);
    if (value == null) return {};
    final rows = jsonDecode(value) as Map<String, dynamic>;
    return rows.map(
      (id, row) =>
          MapEntry(id, LocalCategory.fromJson(row as Map<String, dynamic>)),
    );
  }

  @override
  Future<Map<String, LocalCategory>> readAll(String scope) async {
    await _writes;
    return _read(scope);
  }

  @override
  Future<void> change(
    String scope,
    void Function(Map<String, LocalCategory>) edit,
  ) {
    final write = _writes.then((_) {
      final rows = _read(scope);
      edit(rows);
      // One Hive value holds the rows and rollback data for an atomic write.
      return _box.put(
        scope,
        jsonEncode(rows.map((id, row) => MapEntry(id, row.toJson()))),
      );
    });
    _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }

  @override
  Future<void> close() async {
    await _writes;
    await _box.close();
  }
}
