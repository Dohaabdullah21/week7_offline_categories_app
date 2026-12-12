import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_exception.dart';
import '../../domain/entities/category.dart';
import '../models/category_model.dart';

class CategoryRemoteDataSource {
  CategoryRemoteDataSource(this._dio);

  final Dio _dio;
  static const _path = ApiConstants.categories;
  Options _protected(int? generation) => Options(
    extra: {
      ApiConstants.protectedRequest: true,
      ApiConstants.expectedSessionGeneration: ?generation,
    },
  );

  Future<List<Category>> fetchCategories({int? generation}) async {
    final response = await _dio.get<Object?>(
      _path,
      options: _protected(generation),
    );
    final data = response.data;
    if (response.statusCode != 200 || data is! List) {
      throw ApiException.invalidResponse;
    }
    final categories = data.map(CategoryModel.fromJson).toList();
    if (categories.map((row) => row.id).toSet().length != categories.length) {
      throw ApiException.invalidResponse;
    }
    return categories;
  }

  Future<Category?> addCategory(
    String name, {
    Category? draft,
    int? generation,
  }) async {
    final response = await _dio.post<Object?>(
      _path,
      data: CategoryModel.toJson(name, draft),
      options: _protected(generation),
    );
    final data = response.data;
    if (data != null && data != '') return CategoryModel.fromJson(data);

    // A bodyless success can be identified from a matching same-origin Location.
    final location = response.headers.value('location');
    if (location == null) return null;
    final uri = response.requestOptions.uri.resolve(location);
    if (uri.origin != response.requestOptions.uri.origin ||
        !uri.path.startsWith('$_path/')) {
      return null;
    }
    final id = int.tryParse(uri.path.substring(_path.length + 1));
    if (id == null || id < -2147483648 || id > 2147483647) return null;
    return Category(id: id, name: name, createAt: draft?.createAt);
  }

  Future<void> updateCategory(
    Category category,
    String name, {
    int? generation,
  }) async {
    final id = category.id;
    if (id == null) throw ArgumentError('Update requires a server ID.');
    await _dio.put<void>(
      '$_path/$id',
      data: CategoryModel.toJson(name, category),
      options: _protected(generation),
    );
  }

  Future<void> deleteCategory(int id, {int? generation}) async {
    await _dio.delete<void>('$_path/$id', options: _protected(generation));
  }
}
