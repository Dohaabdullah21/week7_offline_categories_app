import 'sync_status.dart';

class Category {
  const Category({
    this.id,
    String? localId,
    required this.name,
    this.createAt,
    this.status = SyncStatus.synced,
    this.createNeedsReview = false,
  }) : assert(id != null || localId != null),
       _localId = localId;

  static const maxNameLength = 100;

  /// The nullable identifier in the HTTP API.
  final int? id;
  final String? _localId;
  String get localId => _localId ?? 'server:$id';
  final String? name;
  final DateTime? createAt;
  final SyncStatus status;
  final bool createNeedsReview;

  Category copyWith({
    int? id,
    String? localId,
    String? name,
    SyncStatus? status,
    bool? createNeedsReview,
  }) => Category(
    id: id ?? this.id,
    localId: localId ?? this.localId,
    name: name ?? this.name,
    createAt: createAt,
    status: status ?? this.status,
    createNeedsReview: createNeedsReview ?? this.createNeedsReview,
  );
}
