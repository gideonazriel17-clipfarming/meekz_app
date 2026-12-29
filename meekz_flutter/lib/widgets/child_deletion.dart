import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/child_profile.dart';
import '../services/app_providers.dart';
import '../services/data_deletion_service.dart';
import '../services/friendly_error.dart';
import 'meekz_theme.dart';
import 'shared_widgets.dart';
import '../services/app_strings.dart';
import 'app_language_scope.dart';
import '../models/app_enums.dart';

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
          child: Text(context.tr(AppText.cancel)),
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
      title: context.tr(AppText.deletionBinTitle),
      message: binMessageText(context.language, name),
      confirm: context.tr(AppText.deletionMoveToBin),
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
    if (context.mounted) _snack(context, friendlyErrorMessage(e, context.language), error: true);
    return false;
  }
}

/// Deletes [child] permanently after asking. True if fully deleted.
/// Shows its own messages (deleted, or not finished and how it finishes).
Future<bool> deleteChildForever(
    BuildContext context, WidgetRef ref, ChildProfile child) async {
  final uid = ref.read(currentUidProvider);
  final name = child.nameOrNickname;
  final language = context.language;
  if (uid == null ||
      !await _confirm(
        context,
        title: context.tr(AppText.deletionForeverTitle, {'name': name}),
        message: context.tr(AppText.deletionForeverMessage, {'name': name}),
        confirm: context.tr(AppText.deletionDeleteForever),
      ) ||
      !context.mounted) {
    return false;
  }
  final messenger = ScaffoldMessenger.of(context);
  var done = false;
  String? problem;
  try {
    await runWithProgress(
      context,
      context.tr(AppText.deletionDeleting),
      () => ref
          .read(dataDeletionServiceProvider)
          .deleteChildPermanently(userId: uid, childId: child.childId),
    );
    done = true;
  } catch (e) {
    problem = '${friendlyErrorMessage(e, language)} '
        '${appText(language, AppText.deletionUnfinished)}';
  }
  ref.invalidate(childrenProvider(uid));
  ref.invalidate(deletedChildrenProvider(uid));
  messenger.showSnackBar(SnackBar(
    content: Text(done
        ? appText(language, AppText.deletionDeleted, {'name': name})
        : problem!),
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
/// The question before a profile goes to the Recycle Bin.
String binMessageText(LanguageCode language, String name) => appText(
      language,
      AppText.deletionBinMessage,
      {
        'name': name.isEmpty ? appText(language, AppText.deletionThisProfile) : name,
        'days': '${DataDeletionService.recycleBinDays}',
      },
    );

/// The explanation at the top of the Recycle Bin.
String binExplainerText(LanguageCode language) => appText(language,
    AppText.deletionBinExplainer, {'days': '${DataDeletionService.recycleBinDays}'});
