import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/video_override.dart';
import '../utils/constants.dart';

/// Reads the admin's video changes (`videos` collection).
class VideoOverrideRepository {
  VideoOverrideRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<List<VideoOverride>> watchOverrides() {
    return _firestore
        .collection(AppConstants.videosCollection)
        .snapshots()
        .map((snapshot) => parseOverrides(snapshot.docs));
  }

  static List<VideoOverride> parseOverrides(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final overrides = <VideoOverride>[];
    for (final doc in docs) {
      try {
        overrides.add(VideoOverride.fromMap(doc.id, doc.data()));
      } catch (error) {
        debugPrint('Skipping malformed video override ${doc.id}: $error');
      }
    }
    return overrides;
  }
}
