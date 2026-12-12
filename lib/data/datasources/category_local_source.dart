import '../../domain/entities/category.dart';
import '../../domain/entities/sync_status.dart';

class LocalCategory {
  const LocalCategory(
    this.category, {
    this.confirmed,
    this.beforeDelete,
    this.hidden = false,
  });

  final Category category;
  final Category? confirmed;
  final Category? beforeDelete;
  final bool hidden;
  bool get pending => category.status != SyncStatus.synced;

  Map<String, Object?> toJson() => {
    'category': _encode(category),
    if (confirmed != null) 'confirmed': _encode(confirmed!),
    if (beforeDelete != null) 'beforeDelete': _encode(beforeDelete!),
    'hidden': hidden,
  };

  factory LocalCategory.fromJson(Map<String, dynamic> json) => LocalCategory(
    _decode(json['category']),
    confirmed: json['confirmed'] == null ? null : _decode(json['confirmed']),
    beforeDelete: json['beforeDelete'] == null
        ? null
        : _decode(json['beforeDelete']),
    hidden: json['hidden'] as bool,
  );

  static Map<String, Object?> _encode(Category category) => {
    'localId': category.localId,
    'serverId': category.id,
    'name': category.name,
    'createdAt': category.createAt?.toIso8601String(),
    'status': category.status.name,
    'createNeedsReview': category.createNeedsReview,
  };

  static Category _decode(Object? data) {
    final json = data as Map<String, dynamic>;
    final date = json['createdAt'] as String?;
    return Category(
      id: json['serverId'] as int?,
      localId: json['localId'] as String,
      name: json['name'] as String?,
      createAt: date == null ? null : DateTime.parse(date),
      status: SyncStatus.values.byName(json['status'] as String),
      createNeedsReview: json['createNeedsReview'] as bool,
    );
  }
}

abstract class CategoryLocalSource {
  Future<Map<String, LocalCategory>> readAll(String scope);

  /// Atomically commit a group of changes, including rollback snapshots.
  Future<void> change(
    String scope,
    void Function(Map<String, LocalCategory>) edit,
  );
  Future<void> close();

  Future<LocalCategory?> read(String scope, String localId) async =>
      (await readAll(scope))[localId];

  Future<List<LocalCategory>> pending(String scope) async =>
      (await readAll(scope)).values.where((row) => row.pending).toList();

  Future<void> save(String scope, LocalCategory row) =>
      change(scope, (rows) => rows[row.category.localId] = row);

  Future<void> remove(String scope, String localId) =>
      change(scope, (rows) => rows.remove(localId));
}
