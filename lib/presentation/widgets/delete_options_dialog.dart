// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../domain/entities/category.dart';
import '../../domain/entities/sync_status.dart';
import '../controllers/category_controller.dart';
import 'loading_widget.dart';

class DeleteOptionsDialog extends StatelessWidget {
  const DeleteOptionsDialog({
    super.key,
    required this.category,
    required this.controller,
  });

  final Category category;
  final CategoryController controller;

  Future<void> _submit(BuildContext context, {required bool deviceOnly}) async {
    final success = await (deviceOnly
        ? controller.removeFromDevice(category)
        : controller.deleteCategory(category));
    if (context.mounted &&
        success &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final busy = controller.submitting.value;
    final failure = controller.submissionError.value;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final titleStyle = theme.textTheme.titleSmall!.copyWith(
      fontWeight: FontWeight.w700,
    );
    final descriptionStyle = theme.textTheme.bodySmall!;
    final canHide = category.status == SyncStatus.synced;
    final name = category.name ?? 'Unnamed category';
    const localTitle = 'Remove locally';
    const permanentTitle = 'Delete permanently';
    final localDescription = canHide
        ? 'Hide on this device. Keep it on the server.'
        : 'Available after pending changes sync.';
    final permanentDescription = category.id == null
        ? 'Remove this unsent category.'
        : 'Delete from the server when changes sync.';

    // The controls are English. Isolate the category name so its own
    // direction and punctuation are independent of the surrounding UI.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: PopScope(
        canPop: !busy,
        child: AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 20,
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          title: const Text('Remove category'),
          content: SizedBox(
            width: 392,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  label: name,
                  excludeSemantics: true,
                  child: Text(
                    '\u2068$name\u2069',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Equal flex gives both cards the height of the taller card
                // after their text wraps at the available width.
                IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _DeleteActionCard(
                          title: localTitle,
                          description: localDescription,
                          titleStyle: titleStyle,
                          descriptionStyle: descriptionStyle,
                          icon: Icons.phonelink_erase_outlined,
                          accent: colors.primary,
                          container: colors.primaryContainer,
                          onPressed: busy || !canHide
                              ? null
                              : () => _submit(context, deviceOnly: true),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _DeleteActionCard(
                          title: permanentTitle,
                          description: permanentDescription,
                          titleStyle: titleStyle,
                          descriptionStyle: descriptionStyle,
                          icon: Icons.delete_forever_outlined,
                          accent: colors.error,
                          container: colors.errorContainer,
                          onPressed: busy
                              ? null
                              : () => _submit(context, deviceOnly: false),
                        ),
                      ),
                    ],
                  ),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: LoadingWidget(
                      compact: true,
                      label: 'Saving changes',
                    ),
                  ),
                if (failure != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(failure, style: TextStyle(color: colors.error)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  });
}

class _DeleteActionCard extends StatelessWidget {
  const _DeleteActionCard({
    required this.title,
    required this.description,
    required this.titleStyle,
    required this.descriptionStyle,
    required this.icon,
    required this.accent,
    required this.container,
    required this.onPressed,
  });

  static const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 12);
  static const double iconWidth = 36;
  static const double iconGap = 12;
  static const double textGap = 3;

  final String title;
  final String description;
  final TextStyle titleStyle;
  final TextStyle descriptionStyle;
  final IconData icon;
  final Color accent;
  final Color container;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final foreground = enabled ? accent : colors.onSurfaceVariant;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: padding,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        foregroundColor: accent,
        disabledForegroundColor: colors.onSurfaceVariant,
        backgroundColor: Color.alphaBlend(
          container.withValues(alpha: 0.5),
          colors.surface,
        ),
        disabledBackgroundColor: colors.surfaceContainerLow,
        side: BorderSide(
          color: enabled
              ? accent.withValues(alpha: 0.28)
              : colors.outlineVariant,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: iconWidth,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: enabled ? container : colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 22, color: foreground),
            ),
          ),
          const SizedBox(width: iconGap),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: titleStyle.copyWith(color: foreground)),
                const SizedBox(height: textGap),
                Text(
                  description,
                  style: descriptionStyle.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
