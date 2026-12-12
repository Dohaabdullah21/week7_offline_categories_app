import '../../core/network/api_exception.dart';
import '../../domain/entities/category.dart';

abstract final class CategoryModel {
  static Category fromJson(Object? json) {
    if (json is! Map) throw ApiException.invalidResponse;
    final id = json['id'];
    final name = json['name'];
    final created = json['createAt'];
    final date = created is String ? DateTime.tryParse(created) : null;
    if (id is! int ||
        id < -2147483648 ||
        id > 2147483647 ||
        (name != null && name is! String) ||
        (created != null && date == null)) {
      throw ApiException.invalidResponse;
    }
    return Category(id: id, name: name as String?, createAt: date);
  }

  static Map<String, Object> toJson(String name, [Category? category]) => {
    'id': ?category?.id,
    'name': name,
    'createAt': (category?.createAt ?? DateTime.now())
        .toUtc()
        .toIso8601String(),
  };
}
