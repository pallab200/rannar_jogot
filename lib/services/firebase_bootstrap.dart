import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Starts Firebase if the project has been configured.
///
/// The app must keep working for regular users without Firebase, so any
/// failure here (placeholder options, no network on first start, a bad
/// config) leaves [isReady] false and every Firebase feature switched off.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _isReady = false;

  /// True once Firebase.initializeApp has succeeded.
  static bool get isReady => _isReady;

  static Future<bool> initialize() async {
    if (_isReady) return true;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _isReady = true;
    } catch (error) {
      debugPrint('Firebase not started, admin features off: $error');
      _isReady = false;
    }
    return _isReady;
  }
}
