// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../domain/entities/category.dart';
import '../../domain/entities/sync_status.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge(this.category, {super.key});
  final Category category;

  @override
  Widget build(BuildContext context) {
    final (label, background, foreground) = switch (category.status) {
      SyncStatus.synced => (
        'Synced',
        Colors.green.shade100,
        Colors.green.shade900,
      ),
      SyncStatus.pendingCreate => (
        category.createNeedsReview
            ? 'Creation needs review'
            : 'Pending creation',
        Colors.amber.shade100,
        Colors.brown.shade900,
      ),
      SyncStatus.pendingUpdate => (
        'Pending update',
        Colors.blue.shade100,
        Colors.blue.shade900,
      ),
      SyncStatus.pendingDelete => (
        'Pending deletion',
        Colors.orange.shade100,
        Colors.deepOrange.shade900,
      ),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
