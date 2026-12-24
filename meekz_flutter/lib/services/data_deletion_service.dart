import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/firestore_date.dart';
import 'firestore_paths.dart';
import 'meekz_exception.dart';

/// Permanent deletion of a child's data, of all of an adult's data, and
/// the Recycle Bin's 30-day clean-up. Everything runs in the app (the
/// Spark plan has no Cloud Functions), in batched deletes that Firestore
/// rules allow only for the owner.
///
/// If deletion stops half-way (no connection, app closed):
/// 1. the child profile is marked first (`deletionPending`, and moved out
///    of the home list), and it is deleted LAST, so a half-finished
///    deletion always leaves the marked profile behind, never stray data
///    without it;
/// 2. every step can safely run again: each run looks up whatever is left
///    and deletes it;
/// 3. the Recycle Bin finishes marked deletions whenever it is opened, and
///    "Delete permanently" can be pressed again.
///
/// Limitation (documented): the 30-day clean-up runs only when the adult
/// opens the Recycle Bin, not on a server schedule.
class DataDeletionService {
  DataDeletionService({
    FirebaseFirestore? firestore,
    DateTime Function()? clock,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _clock = clock ?? DateTime.now;

  final FirebaseFirestore _firestore;
  final DateTime Function() _clock;

  /// Profiles stay this long in the Recycle Bin.
  static const recycleBinDays = 30;

  /// Firestore allows 500 writes per batch; this leaves room to spare.
  static const batchSize = 450;

  /// A child's data, deleted before the child profile itself.
  static const _childData = [
    FirestorePaths.gameResults,
    FirestorePaths.resultSummaries,
    FirestorePaths.riskClassifications,
    FirestorePaths.screeningSessions,
  ];

  CollectionReference<Map<String, dynamic>> get _children =>
      _firestore.collection(FirestorePaths.children);

  /// Deletes [childId] and every session, game result, classification and
  /// summary recorded for them. Safe to run again after an interruption.
  Future<void> deleteChildPermanently({
    required String userId,
    required String childId,
  }) async {
    final childRef = _children.doc(childId);
    final data = (await childRef.get()).data();
    if (data == null || data['userId'] != userId) {
      throw const MeekzException(DeletionText.childNotFound);
    }
    if (data['deletionPending'] != true) {
      await childRef.update({
        'deletionPending': true,
        'isDeleted': true,
        'deletedAt': data['deletedAt'] ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    for (final collection in _childData) {
      await _deleteWhere(collection, userId: userId, childId: childId);
    }
    await childRef.delete();
  }

  /// Run when the Recycle Bin opens: finishes deletions that were cut off
  /// and deletes profiles that have been in the bin for [recycleBinDays]
  /// days or more. Returns how many profiles were deleted.
  Future<int> tidyRecycleBin({required String userId}) async {
    final binned = await _children
        .where('userId', isEqualTo: userId)
        .where('isDeleted', isEqualTo: true)
        .get();
    final now = _clock();
    var removed = 0;
    for (final doc in binned.docs) {
      final data = doc.data();
      final deletedAt = dateTimeFromFirestore(data['deletedAt']);
      final expired = deletedAt != null &&
          now.difference(deletedAt) >= const Duration(days: recycleBinDays);
      if (data['deletionPending'] == true || expired) {
        await deleteChildPermanently(userId: userId, childId: doc.id);
        removed++;
      }
    }
    return removed;
  }

  /// Deletes every child profile of the adult (including the Recycle Bin)
  /// with all their data, then anything else recorded under the adult.
  /// The adult's own profile is left for the caller (account deletion
  /// removes it last). Safe to run again.
  Future<void> deleteAllData({required String userId}) async {
    final children = await _children.where('userId', isEqualTo: userId).get();
    for (final doc in children.docs) {
      await deleteChildPermanently(userId: userId, childId: doc.id);
    }
    // Anything whose child profile is already gone.
    for (final collection in _childData) {
      await _deleteWhere(collection, userId: userId);
    }
  }

  Future<void> _deleteWhere(
    String collection, {
    required String userId,
    String? childId,
  }) async {
    Query<Map<String, dynamic>> query =
        _firestore.collection(collection).where('userId', isEqualTo: userId);
    if (childId != null) {
      query = query.where('childId', isEqualTo: childId);
    }
    final docs = (await query.get()).docs;
    for (var start = 0; start < docs.length; start += batchSize) {
      final batch = _firestore.batch();
      for (final doc in docs.skip(start).take(batchSize)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }
}

/// Text for deletion (gathered here for localisation later).
abstract final class DeletionText {
  static const childNotFound = 'This child profile could not be found. It '
      'may already have been deleted.';
  static const cannotRestore = 'This profile is being deleted permanently '
      'and cannot be restored.';
}
