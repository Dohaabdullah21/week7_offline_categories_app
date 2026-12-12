// Keep the bundled Material library for compatibility with Flutter 3.x.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../domain/entities/category.dart';
import '../controllers/category_controller.dart';
import '../widgets/category_dialog.dart';
import '../widgets/delete_options_dialog.dart';
import '../widgets/sync_statistics.dart';
import '../widgets/sync_status_badge.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/error_widget.dart';
import '../widgets/loading_widget.dart';

class CategoriesView extends StatefulWidget {
  const CategoriesView({super.key});

  @override
  State<CategoriesView> createState() => _CategoriesViewState();
}

class _CategoriesViewState extends State<CategoriesView> {
  late final CategoryController _controller;

  @override
  void initState() {
    super.initState();
    // The outgoing route can still rebuild after logout unregisters it.
    _controller = Get.find<CategoryController>();
  }

  Future<void> _openDialog(
    BuildContext context, {
    Category? category,
    bool delete = false,
  }) async {
    final current = _controller;
    if (current.isClosed || current.signingOut.value) return;
    current.submissionError.value = null;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => delete
          ? DeleteOptionsDialog(category: category!, controller: current)
          : CategoryDialog(controller: current, category: category),
    );
    if (saved == true &&
        context.mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      Get.snackbar(
        'Categories',
        delete
            ? 'Category removed from the list.'
            : category == null
            ? 'Category added.'
            : 'Category updated.',
      );
    }
  }

  Future<void> _reviewCreation(BuildContext context, Category category) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Check the server before retrying'),
        content: const Text(
          'The server may already have accepted this category. Check the server '
          'using your authorized account. Retry only if it is absent. '
          'Discarding removes this local draft and leaves any server category intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Discard draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verified absent · Retry'),
          ),
        ],
      ),
    );
    if (result == null || !context.mounted) return;
    final saved = await _controller.resolveUncertainCreate(
      category,
      retry: result,
    );
    if (!saved &&
        context.mounted &&
        _controller.submissionError.value != null) {
      Get.snackbar('Categories', _controller.submissionError.value!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _controller;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        actions: [
          IconButton(
            tooltip: 'Synchronize',
            onPressed: current.syncNow,
            icon: const Icon(Icons.sync),
          ),
          Obx(
            () => IconButton(
              tooltip: 'Logout',
              onPressed: current.signingOut.value ? null : current.logout,
              icon: const Icon(Icons.logout),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: Obx(() {
        if (!current.verified.value || current.signingOut.value) {
          return const SizedBox.shrink();
        }
        return FloatingActionButton.extended(
          onPressed: current.submitting.value || current.refreshing.value
              ? null
              : () => _openDialog(context),
          icon: const Icon(Icons.add),
          label: const Text('Add category'),
        );
      }),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Obx(() {
              if (current.signingOut.value) {
                return const LoadingWidget(label: 'Signing out');
              }
              if (current.initialLoading.value) {
                return const LoadingWidget(label: 'Loading categories');
              }
              final error = current.error.value;
              final snapshot = current.snapshot.value;
              final items = snapshot.active;
              final syncError = current.syncError.value;
              final busy = current.submitting.value || current.refreshing.value;
              final showStatistics = current.verified.value;
              return RefreshIndicator(
                onRefresh: current.refreshCategories,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (showStatistics || error != null || syncError != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (showStatistics) SyncStatistics(snapshot),
                              if (syncError != null)
                                RequestErrorWidget(
                                  message: syncError,
                                  onRetry: current.syncNow,
                                ),
                              if (error != null)
                                RequestErrorWidget(
                                  message: error,
                                  onRetry: current.refreshCategories,
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (items.isEmpty && error == null)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyStateWidget(),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
                      sliver: SliverList.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              child: ListTile(
                                leading: Icon(
                                  Icons.folder_outlined,
                                  color: theme.colorScheme.primary,
                                ),
                                title: Text(item.name ?? 'Unnamed category'),
                                subtitle: SyncStatusBadge(item),
                                trailing: item.createNeedsReview
                                    ? IconButton(
                                        tooltip: 'Review creation',
                                        onPressed: busy
                                            ? null
                                            : () => _reviewCreation(
                                                context,
                                                item,
                                              ),
                                        icon: const Icon(Icons.warning_amber),
                                      )
                                    : Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Edit category',
                                            onPressed: busy
                                                ? null
                                                : () => _openDialog(
                                                    context,
                                                    category: item,
                                                  ),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Delete category',
                                            onPressed: busy
                                                ? null
                                                : () => _openDialog(
                                                    context,
                                                    category: item,
                                                    delete: true,
                                                  ),
                                            icon: Icon(
                                              Icons.delete_outline,
                                              color: busy
                                                  ? null
                                                  : theme.colorScheme.error,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
