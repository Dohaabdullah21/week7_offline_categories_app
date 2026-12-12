// Keep the bundled Material library for compatibility with Flutter 3.x.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../domain/entities/category.dart';
import '../controllers/category_controller.dart';
import 'custom_text_field.dart';
import 'form_validation.dart';
import 'loading_widget.dart';

class CategoryDialog extends StatefulWidget {
  const CategoryDialog({super.key, required this.controller, this.category});

  final CategoryController controller;
  final Category? category;

  @override
  State<CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<CategoryDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.category?.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final category = widget.category;
    final controller = widget.controller;
    final success = await (category == null
        ? controller.addCategory(_name.text)
        : controller.updateCategory(category, _name.text));
    if (mounted && success && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    final title = category == null ? 'Add category' : 'Edit category';
    final action = category == null ? 'Save' : 'Update';
    final colors = Theme.of(context).colorScheme;
    return Obx(() {
      final busy = widget.controller.submitting.value;
      final failure = widget.controller.submissionError.value;
      return PopScope(
        canPop: !busy,
        child: AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Form(
                key: _form,
                child: CustomTextField(
                  controller: _name,
                  label: 'Category name',
                  validator: FormValidation.categoryName,
                  maxLength: Category.maxNameLength,
                  enabled: !busy,
                ),
              ),
              if (failure != null) ...[
                const SizedBox(height: 12),
                Text(failure, style: TextStyle(color: colors.error)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: busy
                  ? const LoadingWidget(compact: true, label: 'Saving changes')
                  : Text(action),
            ),
          ],
        ),
      );
    });
  }
}
