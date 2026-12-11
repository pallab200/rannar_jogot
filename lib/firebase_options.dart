// Firebase options for project rannar-jogot-2ebc7, Android app
// com.rannarjogot.app. Generated from the Firebase console's
// google-services.json (the same values `flutterfire configure` writes).
//
// These values identify the Firebase project; they are not secrets. Access
// to the data is controlled by firestore.rules.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  /// Options for the running platform. Only Android is configured; anything
  /// else throws, and FirebaseBootstrap then keeps Firebase switched off.
  static FirebaseOptions get currentPlatform {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }
    throw UnsupportedError(
      'Firebase is only configured for Android in this app.',
    );
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCXGZeYKAYcyOIZ71RC3WyboQqEowNPKY4',
    appId: '1:508487707742:android:62fc6f45b4b036970cd8cf',
    messagingSenderId: '508487707742',
    projectId: 'rannar-jogot-2ebc7',
    storageBucket: 'rannar-jogot-2ebc7.firebasestorage.app',
  );
}
