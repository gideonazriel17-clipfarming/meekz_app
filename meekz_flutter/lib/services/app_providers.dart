import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../classification/risk_classification_service.dart';
import '../models/adult_user_profile.dart';
import '../models/app_enums.dart';
import '../models/child_profile.dart';
import 'account_service.dart';
import 'ai_explanation_client.dart';
import 'auth_service.dart';
import 'child_profile_service.dart';
import 'data_deletion_service.dart';
import 'game_result_service.dart';
import 'result_summary_service.dart';
import 'screening_history_service.dart';
import 'screening_session_service.dart';
import 'session_progress_service.dart';
import 'user_service.dart';

// ─── Database ───────────────────────────────────────────────────────────────
// Every service below reads Firestore through this provider, so widget tests
// can swap in an in-memory stand-in. The app always uses the real database.
final firestoreProvider =
    Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

// ─── Service providers ──────────────────────────────────────────────────────
final authServiceProvider = Provider<AuthService>(
    (ref) => AuthService(userService: ref.watch(userServiceProvider)));
final userServiceProvider = Provider<UserService>(
    (ref) => UserService(firestore: ref.watch(firestoreProvider)));
final childProfileServiceProvider = Provider<ChildProfileService>(
    (ref) => ChildProfileService(firestore: ref.watch(firestoreProvider)));
final screeningSessionServiceProvider = Provider<ScreeningSessionService>(
    (ref) => ScreeningSessionService(firestore: ref.watch(firestoreProvider)));
final gameResultServiceProvider = Provider<GameResultService>(
    (ref) => GameResultService(firestore: ref.watch(firestoreProvider)));
final riskClassificationServiceProvider = Provider<RiskClassificationService>(
    (ref) =>
        RiskClassificationService(firestore: ref.watch(firestoreProvider)));
/// The explanation Worker client (replaced by a fake in tests).
final aiExplanationClientProvider =
    Provider<AiExplanationClient>((ref) => AiExplanationClient());
final resultSummaryServiceProvider = Provider<ResultSummaryService>((ref) =>
    ResultSummaryService(
        firestore: ref.watch(firestoreProvider),
        aiExplanationClient: ref.watch(aiExplanationClientProvider)));
final sessionProgressServiceProvider = Provider<SessionProgressService>(
    (ref) => SessionProgressService(firestore: ref.watch(firestoreProvider)));
final dataDeletionServiceProvider = Provider<DataDeletionService>(
    (ref) => DataDeletionService(firestore: ref.watch(firestoreProvider)));
final accountServiceProvider = Provider<AccountService>((ref) => AccountService(
      auth: ref.watch(authServiceProvider),
      users: ref.watch(userServiceProvider),
      deletion: ref.watch(dataDeletionServiceProvider),
    ));
final screeningHistoryServiceProvider = Provider<ScreeningHistoryService>(
    (ref) => ScreeningHistoryService(firestore: ref.watch(firestoreProvider)));

// ─── Auth state ─────────────────────────────────────────────────────────────
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});

/// The signed-in adult's user id, or null when signed out.
final currentUidProvider = Provider<String?>(
    (ref) => ref.watch(authStateProvider).valueOrNull?.uid);

// ─── Current user profile ───────────────────────────────────────────────────
final userProfileProvider =
    FutureProvider.family<AdultUserProfile, String>((ref, uid) {
  return ref.watch(userServiceProvider).getUserProfile(uid);
});

// ─── Children for current user ──────────────────────────────────────────────
final childrenProvider =
    FutureProvider.family<List<ChildProfile>, String>((ref, uid) {
  return ref.watch(childProfileServiceProvider).getActiveChildProfiles(uid);
});

// ─── Deleted Children (Recycle Bin) for current user ──────────────────────────
final deletedChildrenProvider =
    FutureProvider.family<List<ChildProfile>, String>((ref, uid) {
  return ref.watch(childProfileServiceProvider).getDeletedChildProfiles(uid);
});

// ─── Selected language (cached in session) ──────────────────────────────────
final selectedLanguageProvider =
    StateProvider<LanguageCode>((ref) => LanguageCode.en);
