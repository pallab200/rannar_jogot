// PLACEHOLDER. Replace this file by running `flutterfire configure` in the
// project root (see docs/ADMIN_PANEL_SETUP.md). The generated file has the
// same class and getter, so no other code needs to change.
//
// Until then the app runs exactly as before: FirebaseBootstrap catches the
// error below, and the admin panel and Firestore overrides stay switched off.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  /// Throws while this placeholder is in place; FirebaseBootstrap relies on
  /// that to keep Firebase switched off.
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Firebase is not configured yet. Run `flutterfire configure` to '
      'generate lib/firebase_options.dart.',
    );
  }
}
