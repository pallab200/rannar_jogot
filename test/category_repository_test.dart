import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rannar_jogot/data/category_repository.dart';
import 'package:rannar_jogot/models/category_model.dart';

CategoryModel _category(String id, int order) => CategoryModel(
  id: id,
  nameEn: id,
  nameBn: id,
  icon: 'x',
  gradientColors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
  keywords: const [],
  order: order,
);

void main() {
  test('sortByOrder sorts by order, then id, without changing the input', () {
    final input = [
      _category('rice', 20),
      _category('beef', 10),
      _category('fish', 20),
      _category('cake', 0),
    ];

    final sorted = CategoryRepository.sortByOrder(input);

    expect(sorted.map((c) => c.id), ['cake', 'beef', 'fish', 'rice']);
    expect(input.first.id, 'rice');
  });
}
