// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/network_service.dart';
import '../../core/services/sync_service.dart';

class GlobalConnectionBanner extends StatelessWidget {
  const GlobalConnectionBanner({
    super.key,
    required this.network,
    required this.sync,
    required this.child,
  });

  final NetworkService network;
  final SyncService sync;
  final Widget child;

  @override
  Widget build(BuildContext context) => Obx(() {
    final offline = network.hasChecked.value && !network.isOnline.value;
    final syncing = sync.isSyncing;
    final show = offline || syncing;
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        if (show)
          Material(
            color: offline ? Colors.amber.shade200 : colors.primaryContainer,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (offline)
                      const Icon(
                        Icons.cloud_off_outlined,
                        color: Colors.black87,
                      )
                    else
                      const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        offline
                            ? 'You are offline. Changes will sync when connected.'
                            : 'Synchronizing categories…',
                        style: TextStyle(
                          color: offline
                              ? Colors.black87
                              : colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: show,
            child: child,
          ),
        ),
      ],
    );
  });
}
