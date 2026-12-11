import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/category_repository.dart';
import '../data/video_override_repository.dart';
import '../models/video_override.dart';
import '../providers/video_provider.dart';
import 'firebase_bootstrap.dart';

/// Streams the admin's categories and video changes from Firestore into
/// [VideoProvider]. Does nothing when Firebase isn't configured.
///
/// If Firestore fails, the app keeps the built-in categories and the
/// automatic feed, so an outage never empties the app.
class RemoteContentSync {
  RemoteContentSync({required VideoProvider videoProvider})
    : _videoProvider = videoProvider;

  final VideoProvider _videoProvider;
  StreamSubscription<Object?>? _categoriesSub;
  StreamSubscription<Object?>? _overridesSub;

  void start() {
    if (!FirebaseBootstrap.isReady || _categoriesSub != null) return;

    _categoriesSub = CategoryRepository().watchCategories().listen(
      _videoProvider.updateRemoteCategories,
      onError: (Object error) =>
          debugPrint('Category sync failed, using built-in list: $error'),
    );
    _overridesSub = VideoOverrideRepository().watchOverrides().listen(
      (overrides) => _videoProvider.updateOverrides(VideoOverrideSet(overrides)),
      onError: (Object error) =>
          debugPrint('Video override sync failed: $error'),
    );
  }

  void dispose() {
    _categoriesSub?.cancel();
    _overridesSub?.cancel();
    _categoriesSub = null;
    _overridesSub = null;
  }
}
