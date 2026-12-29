import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import '../models/app_enums.dart';
import 'app_strings.dart';
import 'meekz_exception.dart';

/// Turns any error into a short, calm message for the adult, in [language]
/// (the interface language; English if not given).
///
/// AGENTS.md: users never see raw errors, stack traces or technical codes.
/// A [MeekzException] already carries a message written for the adult;
/// connection problems get one shared message; anything unexpected gets a
/// general message (the details stay out of the screen).
String friendlyErrorMessage(Object error,
    [LanguageCode language = LanguageCode.en]) {
  if (error is MeekzException) {
    return error.messageIn(language);
  }
  return appText(language, friendlyErrorKey(error));
}

/// The text key for an error that is not a [MeekzException].
AppText friendlyErrorKey(Object error) {
  if (error is TimeoutException) {
    return AppText.errorOffline;
  }
  // FirebaseAuthException is a FirebaseException too.
  if (error is FirebaseException) {
    switch (error.code) {
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return AppText.errorOffline;
      case 'permission-denied':
      case 'unauthenticated':
        return AppText.errorNoAccess;
      case 'not-found':
        return AppText.errorNotFound;
      // Sign-in problems (account screen, forgot password).
      case 'wrong-password':
      case 'invalid-credential':
        return AppText.errorWrongPassword;
      case 'too-many-requests':
        return AppText.errorTooManyAttempts;
      case 'requires-recent-login':
      case 'user-mismatch':
      case 'user-token-expired':
        return AppText.errorSignInAgain;
      case 'invalid-email':
        return AppText.errorInvalidEmail;
    }
  }
  return AppText.errorGeneral;
}
