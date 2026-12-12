import '../entities/category.dart';
import '../entities/category_snapshot.dart';

abstract interface class CategoryRepository {
  Future<CategorySnapshot> read();
  Future<void> addCategory(String name);
  Future<void> updateCategory(Category category, String name);
  Future<void> deleteCategory(Category category);
  Future<void> removeFromDevice(Category category);
  Future<void> resolveUncertainCreate(Category category, {required bool retry});
  Future<List<String>> sync();
}
