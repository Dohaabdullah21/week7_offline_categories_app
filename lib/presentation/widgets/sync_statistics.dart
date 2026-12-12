// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../domain/entities/category_snapshot.dart';

class SyncStatistics extends StatelessWidget {
  const SyncStatistics(this.snapshot, {super.key});
  final CategorySnapshot snapshot;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 4,
    children: [
      Text('Active: ${snapshot.active.length}'),
      Text('Synced: ${snapshot.synced}'),
      Text('Pending: ${snapshot.pending}'),
      if (snapshot.pendingDeletes > 0)
        Text(
          'Pending deletions: ${snapshot.pendingDeletes}',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );
}
