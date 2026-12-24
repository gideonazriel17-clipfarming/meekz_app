import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/adult_user_profile.dart';
import '../models/app_enums.dart';
import 'firestore_paths.dart';
import 'meekz_exception.dart';

class UserService {
  UserService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection(FirestorePaths.users);

  Future<void> createUserProfile({
    required String userId,
    required String name,
    required String email,
    required AdultRole role,
    required bool consentAccepted,
  }) async {
    await _users.doc(userId).set({
      'userId': userId,
      'name': name.trim(),
      'email': email.trim(),
      'role': role.value,
      'consentAccepted': consentAccepted,
      'consentUpdatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// The adult's profile. Throws [MissingUserProfileException] if there is
  /// none (for example, sign-up was interrupted): the app then shows the
  /// consent screen. Consent is never recorded automatically (user
  /// decision, 21 Dec 2026).
  Future<AdultUserProfile> getUserProfile(String userId) async {
    final snapshot = await _users.doc(userId).get();
    final data = snapshot.data();

    if (data == null) {
      throw const MissingUserProfileException();
    }

    return AdultUserProfile.fromFirestore(data);
  }

  Future<void> updateUserProfile({
    required String userId,
    String? name,
    AdultRole? role,
  }) async {
    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (name != null) {
      updates['name'] = name.trim();
    }

    if (role != null) {
      updates['role'] = role.value;
    }

    await _users.doc(userId).update(updates);
  }

  Future<void> updateConsent({
    required String userId,
    required bool consentAccepted,
  }) async {
    await _users.doc(userId).update({
      'consentAccepted': consentAccepted,
      'consentUpdatedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Deletes the adult's own profile (account deletion, last data step).
  Future<void> deleteUserProfile(String userId) => _users.doc(userId).delete();
}

/// The signed-in adult has no profile yet, so consent has not been given.
class MissingUserProfileException extends MeekzException {
  const MissingUserProfileException()
      : super('Please finish setting up your account and review the '
            'consent statement.');
}
