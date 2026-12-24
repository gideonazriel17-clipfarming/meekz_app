import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import 'meekz_exception.dart';

/// Turns any error into a short, calm message for the adult.
///
/// AGENTS.md: users never see raw errors, stack traces or technical codes.
/// A [MeekzException] already carries a message written for the adult;
/// connection problems get one shared message; anything unexpected gets a
/// general message (the details stay out of the screen).
String friendlyErrorMessage(Object error) {
  if (error is MeekzException) {
    return error.message;
  }
  if (error is TimeoutException) {
    return ErrorText.offline;
  }
  // FirebaseAuthException is a FirebaseException too.
  if (error is FirebaseException) {
    switch (error.code) {
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return ErrorText.offline;
      case 'permission-denied':
      case 'unauthenticated':
        return ErrorText.noAccess;
      case 'not-found':
        return ErrorText.notFound;
      // Sign-in problems (account screen, forgot password).
      case 'wrong-password':
      case 'invalid-credential':
        return ErrorText.wrongPassword;
      case 'too-many-requests':
        return ErrorText.tooManyAttempts;
      case 'requires-recent-login':
      case 'user-mismatch':
      case 'user-token-expired':
        return ErrorText.signInAgain;
      case 'invalid-email':
        return ErrorText.invalidEmail;
    }
  }
  return ErrorText.general;
}

/// Error messages (gathered here for localisation later).
abstract final class ErrorText {
  static const offline =
      'There seems to be no internet connection. Please check the '
      'connection and try again.';
  static const noAccess =
      'This could not be opened with your account. Please sign in again.';
  static const notFound = 'This item could not be found. It may have been '
      'deleted.';
  static const general = 'Something went wrong. Please try again.';
  static const pageNotFound = 'This page could not be found.';
  static const wrongPassword = 'That password is not correct. Please try '
      'again.';
  static const tooManyAttempts = 'There have been too many attempts. Please '
      'wait a few minutes and try again.';
  static const signInAgain = 'For your safety, please sign out, sign in '
      'again, and then try once more.';
  static const invalidEmail = 'Please enter a valid email address.';
  static const backHome = 'Back to home';
  static const tryAgain = 'Try again';
}
