import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/category_repository.dart';
import '../data/video_override_repository.dart';
import '../models/category_model.dart';
import '../models/video_override.dart';
import '../services/category_service.dart';
import '../utils/constants.dart';

/// Thrown when a category can't be deleted because videos still use it.
class CategoryInUseException implements Exception {
  const CategoryInUseException(this.categoryId);
  final String categoryId;

  @override
  String toString() => 'Category "$categoryId" still has videos.';
}

/// Every admin write lives here. Each write adds `updatedAt` (server time)
/// and `updatedBy` (the admin's uid), which the Firestore rules require.
class AdminRepository {
  AdminRepository({required this.uid, FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final String uid;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _categories =>
      _firestore.collection(AppConstants.categoriesCollection);

  CollectionReference<Map<String, dynamic>> get _videos =>
      _firestore.collection(AppConstants.videosCollection);

  Map<String, dynamic> get _stamp => {
    'updatedAt': FieldValue.serverTimestamp(),
    'updatedBy': uid,
  };

  // ---------------------------------------------------------------------------
  // Categories

  /// All categories, active and inactive, in display order.
  Stream<List<CategoryModel>> watchAllCategories() {
    return _categories
        .orderBy('order')
        .snapshots()
        .map((snapshot) => CategoryRepository.parseCategories(snapshot.docs));
  }

  Future<bool> categoryExists(String id) async {
    final doc = await _categories.doc(id).get();
    return doc.exists;
  }

  /// Creates or fully replaces a category document.
  Future<void> saveCategory(CategoryModel category) {
    return _categories.doc(category.id).set({
      ...category.toFirestoreFields(),
      ..._stamp,
    });
  }

  Future<void> setCategoryActive(String id, bool active) {
    return _categories.doc(id).update({'active': active, ..._stamp});
  }

  /// Rewrites `order` for every category in one batch, in steps of 10.
  Future<void> reorderCategories(List<CategoryModel> ordered) {
    final batch = _firestore.batch();
    for (var i = 0; i < ordered.length; i++) {
      batch.update(_categories.doc(ordered[i].id), {'order': i * 10, ..._stamp});
    }
    return batch.commit();
  }

  /// Hard delete, only allowed when no admin video points at the category.
  /// Prefer [setCategoryActive] with false, which can be undone.
  Future<void> deleteCategory(String id) async {
    final inUse = await _videos
        .where('categoryId', isEqualTo: id)
        .limit(1)
        .get();
    if (inUse.docs.isNotEmpty) {
      throw CategoryInUseException(id);
    }
    await _categories.doc(id).delete();
  }

  /// Copies the categories built into the app into Firestore. Existing
  /// documents with the same id are left alone.
  Future<int> importBuiltInCategories() async {
    final existing = await _categories.get();
    final existingIds = existing.docs.map((d) => d.id).toSet();
    final batch = _firestore.batch();
    var added = 0;
    for (final category in CategoryService.builtInCategories()) {
      if (existingIds.contains(category.id)) continue;
      batch.set(_categories.doc(category.id), {
        ...category.toFirestoreFields(),
        ..._stamp,
      });
      added++;
    }
    if (added > 0) await batch.commit();
    return added;
  }

  // ---------------------------------------------------------------------------
  // Videos

  Stream<List<VideoOverride>> watchVideoOverrides() {
    return _videos.snapshots().map(
      (snapshot) => VideoOverrideRepository.parseOverrides(snapshot.docs),
    );
  }

  Future<VideoOverride?> getVideoOverride(String videoId) async {
    final doc = await _videos.doc(videoId).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return VideoOverride.fromMap(doc.id, data);
  }

  /// Creates or updates a video document. `createdAt` is written only for a
  /// new document.
  Future<void> saveVideoOverride(
    VideoOverride override, {
    required bool isNew,
  }) {
    return _videos.doc(override.id).set({
      ...override.toFirestoreFields(),
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
      ..._stamp,
    }, SetOptions(merge: true));
  }

  Future<void> deleteVideoOverride(String videoId) {
    return _videos.doc(videoId).delete();
  }

  /// Rewrites `order` for pinned videos in one batch, in steps of 10.
  Future<void> reorderPinned(List<VideoOverride> ordered) {
    final batch = _firestore.batch();
    for (var i = 0; i < ordered.length; i++) {
      batch.update(_videos.doc(ordered[i].id), {'order': i * 10, ..._stamp});
    }
    return batch.commit();
  }
}
