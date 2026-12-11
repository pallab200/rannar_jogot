import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'admin_repository.dart';

/// Turns an admin write error into a short message for a snack bar.
String describeAdminError(Object error) {
  if (error is CategoryInUseException) {
    return 'Videos still use this category. Move or delete them first, '
        'or deactivate the category instead.';
  }
  if (error is StateError) {
    return error.message;
  }
  if (error is FirebaseException && error.code == 'permission-denied') {
    return 'Firestore refused the change. Check that the rules are deployed '
        'with your uid, and that the category exists in Firestore.';
  }
  if (error is FirebaseAuthException) {
    return error.message ?? 'Sign-in failed (${error.code}).';
  }
  if (error is FirebaseException) {
    return error.message ?? 'Firestore error (${error.code}).';
  }
  return 'Something went wrong: $error';
}

void showAdminSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Runs an admin write and reports the result in a snack bar.
/// Returns true when the write succeeded.
Future<bool> runAdminAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null && context.mounted) showAdminSnack(context, success);
    return true;
  } catch (error) {
    if (context.mounted) showAdminSnack(context, describeAdminError(error));
    return false;
  }
}
