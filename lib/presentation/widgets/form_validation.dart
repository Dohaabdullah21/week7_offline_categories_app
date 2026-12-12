import '../../domain/entities/category.dart';

abstract final class FormValidation {
  static String? email(String? value) {
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) =>
      value == null || value.isEmpty ? 'Enter your password.' : null;

  static String? confirmPassword(String? value, String password) =>
      value == null || value.isEmpty || value != password
      ? 'Passwords must match.'
      : null;

  static String? categoryName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Enter a category name.';
    if (name.length > Category.maxNameLength) {
      return 'Use at most ${Category.maxNameLength} characters.';
    }
    return null;
  }
}
