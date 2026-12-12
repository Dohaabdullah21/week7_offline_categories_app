import 'category.dart';
import 'sync_status.dart';

class CategorySnapshot {
  const CategorySnapshot(this.active, {this.pendingDeletes = 0});

  final List<Category> active;
  final int pendingDeletes;
  int get synced =>
      active.where((row) => row.status == SyncStatus.synced).length;
  int get pending => active.length - synced + pendingDeletes;
}
