import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/firebase_bootstrap.dart';
import '../utils/constants.dart';

/// The signed-in account, if any. Only the admin ever signs in; regular
/// users use the app without an account. (Not called AuthProvider, because
/// firebase_auth already exports a class with that name.)
class AdminAuthProvider extends ChangeNotifier {
  AdminAuthProvider() {
    if (FirebaseBootstrap.isReady) {
      _user = FirebaseAuth.instance.currentUser;
      _subscription = FirebaseAuth.instance.authStateChanges().listen((user) {
        _user = user;
        notifyListeners();
      });
    }
  }

  StreamSubscription<User?>? _subscription;
  User? _user;

  /// False when Firebase isn't configured; the admin panel is then off.
  bool get isAvailable => FirebaseBootstrap.isReady;

  User? get user => _user;

  bool get isSignedIn => _user != null;

  /// Single admin: the account whose uid matches [AppConstants.adminUid].
  /// This only decides what the app shows; the Firestore rules enforce it.
  bool get isAdmin =>
      AppConstants.adminUid.isNotEmpty && _user?.uid == AppConstants.adminUid;

  Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    await FirebaseAuth.instance.signInWithProvider(provider);
  }

  Future<void> signOut() => FirebaseAuth.instance.signOut();

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
