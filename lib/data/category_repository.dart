import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/category_model.dart';
import '../utils/constants.dart';

/// Read-only access to categories for regular users.
class CategoryRepository {
  CategoryRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Active categories in display order. The rules only allow users to read
  /// active categories, so the `active == true` filter is required. Sorting
  /// happens here rather than with orderBy, so the query needs no composite
  /// index in Firestore.
  Stream<List<CategoryModel>> watchCategories() {
    return _firestore
        .collection(AppConstants.categoriesCollection)
        .where('active', isEqualTo: true)
        .snapshots()
        .map((snapshot) => sortByOrder(parseCategories(snapshot.docs)));
  }

  /// Sorts by `order`, then by id so equal orders stay stable.
  static List<CategoryModel> sortByOrder(List<CategoryModel> categories) {
    return [...categories]..sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });
  }

  /// Turns category documents into models, skipping any malformed document
  /// instead of failing the whole list.
  static List<CategoryModel> parseCategories(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final categories = <CategoryModel>[];
    for (final doc in docs) {
      try {
        categories.add(CategoryModel.fromMap({...doc.data(), 'id': doc.id}));
      } catch (error) {
        debugPrint('Skipping malformed category ${doc.id}: $error');
      }
    }
    return categories;
  }
}
