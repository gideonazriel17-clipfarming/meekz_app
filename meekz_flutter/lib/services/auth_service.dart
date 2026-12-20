import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_enums.dart';
import 'user_service.dart';

class AuthService {
  AuthService({
    FirebaseAuth? firebaseAuth,
    UserService? userService,
  })  : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
        _userService = userService ?? UserService();

  final FirebaseAuth _firebaseAuth;
  final UserService _userService;

  User? getCurrentUser() => _firebaseAuth.currentUser;

  Stream<User?> authStateChanges() => _firebaseAuth.authStateChanges();

  Future<UserCredential> signUpAdult({
    required String email,
    required String password,
    required String name,
    required AdultRole role,
    required bool consentAccepted,
  }) async {
    final credential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;
    if (user != null) {
      await _userService.createUserProfile(
        userId: user.uid,
        name: name,
        email: email,
        role: role,
        consentAccepted: consentAccepted,
      );
    }

    return credential;
  }

  Future<UserCredential> login({
    required String email,
    required String password,
  }) {
    return _firebaseAuth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> logout() => _firebaseAuth.signOut();

  /// Emails a link to choose a new password. Firebase does not say whether
  /// an account exists for [email], so the app's message does not either.
  Future<void> sendPasswordReset(String email) =>
      _firebaseAuth.sendPasswordResetEmail(email: email.trim());

  /// Confirms the signed-in adult's password, as Firebase requires shortly
  /// before deleting an account (otherwise 'requires-recent-login').
  Future<void> reauthenticate(String password) async {
    final user = _firebaseAuth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw FirebaseAuthException(code: 'requires-recent-login');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
  }

  /// Deletes the signed-in adult's sign-in. Firebase then signs them out.
  Future<void> deleteSignIn() async {
    await _firebaseAuth.currentUser?.delete();
  }
}
