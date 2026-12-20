import 'auth_service.dart';
import 'data_deletion_service.dart';
import 'user_service.dart';

/// The adult's own account: consent and account deletion.
class AccountService {
  AccountService({
    required AuthService auth,
    required UserService users,
    required DataDeletionService deletion,
  })  : _auth = auth,
        _users = users,
        _deletion = deletion;

  final AuthService _auth;
  final UserService _users;
  final DataDeletionService _deletion;

  /// Withdraws consent: new screenings are blocked from now on. Results
  /// already saved stay until the adult deletes them, unless
  /// [deleteAllData] is true (every child profile, including the Recycle
  /// Bin, with all screenings and reports).
  Future<void> withdrawConsent({
    required String userId,
    required bool deleteAllData,
  }) async {
    // Withdraw first, so screenings are blocked even if deletion stops.
    await _users.updateConsent(userId: userId, consentAccepted: false);
    if (deleteAllData) {
      await _deletion.deleteAllData(userId: userId);
    }
  }

  /// Records consent again, after the adult has read the statement.
  Future<void> giveConsent({required String userId}) =>
      _users.updateConsent(userId: userId, consentAccepted: true);

  /// Deletes the account and everything recorded under it.
  ///
  /// Order: confirm the password first (so a wrong password deletes
  /// nothing), then all data, then the adult's profile, and the sign-in
  /// LAST, because the data can only be deleted while signed in. Every
  /// step can run again, so if it stops half-way the adult can try again.
  Future<void> deleteAccount({
    required String userId,
    required String password,
  }) async {
    await _auth.reauthenticate(password);
    await _deletion.deleteAllData(userId: userId);
    await _users.deleteUserProfile(userId);
    await _auth.deleteSignIn();
  }
}
