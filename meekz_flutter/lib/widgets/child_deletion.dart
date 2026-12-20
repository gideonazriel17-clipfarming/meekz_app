import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/child_profile.dart';
import '../services/app_providers.dart';
import '../services/data_deletion_service.dart';
import '../services/friendly_error.dart';
import 'meekz_theme.dart';

/// The two ways to remove a child, with honest wording and a confirmation
/// that names the child:
/// - Move to Recycle Bin: hidden, kept with all results, can be restored,
///   deleted permanently after 30 days;
/// - Delete permanently: the profile and every screening, game result,
///   classification and summary, at once. Cannot be undone.

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MeekzRadius.xl)),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(ChildDeletionText.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child:
              Text(confirm, style: const TextStyle(color: MeekzColors.danger)),
        ),
      ],
    ),
  );
  return answer == true;
}

/// Asks before moving [name] to the Recycle Bin.
Future<bool> confirmMoveToBin(BuildContext context, String name) => _confirm(
      context,
      title: ChildDeletionText.binTitle,
      message: ChildDeletionText.binMessage(name),
      confirm: ChildDeletionText.moveToBin,
    );

/// Moves [child] to the Recycle Bin after asking. True if moved.
Future<bool> moveChildToBin(
    BuildContext context, WidgetRef ref, ChildProfile child) async {
  final uid = ref.read(currentUidProvider);
  if (uid == null || !await confirmMoveToBin(context, child.nameOrNickname)) {
    return false;
  }
  try {
    await ref
        .read(childProfileServiceProvider)
        .softDeleteChildProfile(userId: uid, childId: child.childId);
    ref.invalidate(childrenProvider(uid));
    ref.invalidate(deletedChildrenProvider(uid));
    return true;
  } catch (e) {
    if (context.mounted) _snack(context, friendlyErrorMessage(e), error: true);
    return false;
  }
}

/// Deletes [child] permanently after asking. True if fully deleted.
/// Shows its own messages (deleted, or not finished and how it finishes).
Future<bool> deleteChildForever(
    BuildContext context, WidgetRef ref, ChildProfile child) async {
  final uid = ref.read(currentUidProvider);
  final name = child.nameOrNickname;
  if (uid == null ||
      !await _confirm(
        context,
        title: ChildDeletionText.foreverTitle(name),
        message: ChildDeletionText.foreverMessage(name),
        confirm: ChildDeletionText.deleteForever,
      ) ||
      !context.mounted) {
    return false;
  }
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Expanded(child: Text(ChildDeletionText.deleting)),
          ],
        ),
      ),
    ),
  );
  var done = false;
  String? problem;
  try {
    await ref
        .read(dataDeletionServiceProvider)
        .deleteChildPermanently(userId: uid, childId: child.childId);
    done = true;
  } catch (e) {
    problem = '${friendlyErrorMessage(e)} ${ChildDeletionText.unfinished}';
  }
  navigator.pop(); // the progress dialog
  ref.invalidate(childrenProvider(uid));
  ref.invalidate(deletedChildrenProvider(uid));
  messenger.showSnackBar(SnackBar(
    content: Text(done ? ChildDeletionText.deleted(name) : problem!),
    backgroundColor: done ? MeekzColors.primary : MeekzColors.danger,
  ));
  return done;
}

void _snack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: error ? MeekzColors.danger : MeekzColors.primary,
  ));
}

/// Text for removing a child (gathered here for localisation later).
abstract final class ChildDeletionText {
  static const moreOptions = 'More options';
  static const cancel = 'Cancel';

  static const moveToBin = 'Move to Recycle Bin';
  static const binTitle = 'Move to Recycle Bin?';
  static String binMessage(String name) =>
      '${name.isEmpty ? 'This profile' : name} will be moved to the Recycle '
      'Bin with all screening results. You can restore it from the Recycle '
      'Bin on the home screen within '
      '${DataDeletionService.recycleBinDays} days; after that it is deleted '
      'permanently.';

  static const deleteForever = 'Delete permanently';
  static String foreverTitle(String name) => 'Delete $name permanently?';
  static String foreverMessage(String name) =>
      'This deletes $name\'s profile and all of their screenings, game '
      'results and reports from Meekz. This cannot be undone.';
  static const deleting = 'Deleting…';
  static String deleted(String name) => '$name was deleted permanently.';
  static const unfinished = 'The deletion is not finished yet. It will '
      'finish when you open the Recycle Bin, or you can try again there.';

  static const binExplainer = 'Profiles here are hidden from the home screen '
      'and keep their results. Each one is deleted permanently '
      '${DataDeletionService.recycleBinDays} days after it was moved here. '
      'Meekz does this when you open the Recycle Bin.';
  static String goesOn(String date) => 'Deleted permanently after $date';
  static const pending = 'Deletion not finished';
  static const finishDeleting = 'Finish deleting';
}
