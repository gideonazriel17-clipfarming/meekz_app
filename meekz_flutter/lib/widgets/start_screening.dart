import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../models/child_profile.dart';
import '../models/screening_session.dart';
import '../services/app_providers.dart';
import '../services/app_router.dart';
import '../services/friendly_error.dart';
import 'meekz_theme.dart';
import 'shared_widgets.dart';

/// Starts a screening for [child], or resumes the one already open.
/// Completes when the adult comes back from the screening.
///
/// - If a screening is unfinished, the adult chooses: resume it, or
///   discard it and start a new one (never two open at once).
/// - A new screening starts only after the adult confirms, each time
///   (user decision, 21 Dec 2026), and uses the child's preferred language
///   for the games and the report.
/// - Problems are shown as a calm message, never a raw error.
Future<void> startOrResumeScreening(
  BuildContext context,
  WidgetRef ref,
  ChildProfile child,
) async {
  final uid = ref.read(currentUidProvider);
  if (uid == null) {
    return;
  }
  final sessions = ref.read(screeningSessionServiceProvider);
  try {
    // Withdrawn consent blocks new screenings and resuming old ones.
    final profile = await ref.read(userServiceProvider).getUserProfile(uid);
    if (!profile.consentAccepted) {
      if (context.mounted) await showConsentNeeded(context);
      return;
    }
    if (!context.mounted) {
      return;
    }
    final open = await sessions.getOpenSessionForChild(
      userId: uid,
      childId: child.childId,
    );
    if (!context.mounted) {
      return;
    }
    if (open != null) {
      final choice =
          await _askResumeOrDiscard(context, child.nameOrNickname, open);
      if (!context.mounted || choice == null) {
        return;
      }
      if (choice == _OpenChoice.resume) {
        await openAssessment(context, open);
        return;
      }
    }
    final confirmed = await confirmNewScreening(context, child.nameOrNickname);
    if (!confirmed || !context.mounted) {
      return;
    }
    final session = await runWithProgress(
        context, StartScreeningText.starting, () async {
      // The unfinished one is discarded only once the new one is confirmed.
      if (open != null) {
        await ref
            .read(sessionProgressServiceProvider)
            .discard(userId: uid, sessionId: open.sessionId);
      }
      return sessions.startSession(
        userId: uid,
        childId: child.childId,
        language: child.preferredLanguage,
        consentConfirmed: true,
      );
    });
    if (context.mounted) {
      await openAssessment(context, session);
    }
  } catch (e) {
    if (context.mounted) {
      showProblem(context, e);
    }
  }
}

/// Opens the screening's activities; completes when the adult comes back.
Future<void> openAssessment(BuildContext context, ScreeningSession session) {
  return context.push(
    MeekzRoutes.assessment
        .replaceAll(':childId', session.childId)
        .replaceAll(':sessionId', session.sessionId),
  );
}

enum _OpenChoice { resume, discardAndStartNew }

Future<_OpenChoice?> _askResumeOrDiscard(
  BuildContext context,
  String childName,
  ScreeningSession open,
) {
  final started = open.startedAt ?? open.createdAt;
  return showDialog<_OpenChoice>(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MeekzRadius.xl)),
      title: const Text(StartScreeningText.openTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(StartScreeningText.openMessage(
            childName,
            started == null ? null : DateFormat('d MMM yyyy').format(started),
            open.domainsCompleted.length,
          )),
          const SizedBox(height: 12),
          const Text(StartScreeningText.discardNote),
        ],
      ),
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(StartScreeningText.cancel),
        ),
        TextButton(
          onPressed: () =>
              Navigator.pop(context, _OpenChoice.discardAndStartNew),
          child: const Text(StartScreeningText.discardAndNew),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _OpenChoice.resume),
          child: const Text(StartScreeningText.resume),
        ),
      ],
    ),
  );
}

/// A calm message at the bottom of the screen for [error].
void showProblem(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(friendlyErrorMessage(error)),
    backgroundColor: MeekzColors.danger,
  ));
}

/// Asks the adult to confirm before a new screening. True if confirmed.
Future<bool> confirmNewScreening(BuildContext context, String childName) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MeekzRadius.xl)),
      title: const Text(StartScreeningText.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(StartScreeningText.intro(childName)),
            const SizedBox(height: 12),
            for (final point in StartScreeningText.points(childName))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2, right: 8),
                      child: Icon(Icons.check_rounded,
                          size: 18, color: MeekzColors.primary),
                    ),
                    Expanded(child: Text(point)),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(StartScreeningText.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text(StartScreeningText.confirm),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Text for starting a screening (gathered here for localisation later).
abstract final class StartScreeningText {
  static const starting = 'Starting the screening…';
  static const title = 'Before you start';
  static String intro(String name) =>
      'Please confirm the following before $name begins this screening:';
  static List<String> points(String name) => [
        'I am $name\'s parent or guardian, or I have their permission for '
            'this screening.',
        '$name is ready to play now, and I will stay nearby.',
        'I understand that Meekz gives preliminary screening indicators '
            'only, not a professional assessment.',
      ];
  static const cancel = 'Cancel';
  static const confirm = 'I confirm, start';

  static const openTitle = 'Unfinished screening';
  static String openMessage(String name, String? date, int done) =>
      '$name has a screening that was started${date == null ? '' : ' on $date'} '
      'and is not finished ($done of 3 activities done).';
  static const discardNote = 'If you discard it, the activities already '
      'played in it will not be used in any report.';
  static const resume = 'Resume';
  static const discardAndNew = 'Discard and start new';
}

/// Explains that consent is needed, with a way to the Account screen.
Future<void> showConsentNeeded(BuildContext context) async {
  final review = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text(ConsentGateText.title),
      content: const Text(ConsentGateText.message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(ConsentGateText.close),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text(ConsentGateText.review),
        ),
      ],
    ),
  );
  if (review == true && context.mounted) {
    context.push(MeekzRoutes.account);
  }
}

/// Text for withdrawn consent (gathered here for localisation later).
abstract final class ConsentGateText {
  static const title = 'Consent needed';
  static const message = 'You have withdrawn consent, so new screenings '
      'cannot be started or continued. Your saved results are still here. '
      'To screen again, give consent on the Account screen.';
  static const close = 'Close';
  static const review = 'Go to Account';
  static const notice = 'Consent withdrawn: new screenings are paused.';
  static const blocked = 'Consent has been withdrawn, so this activity '
      'cannot be played. You can give consent again on the Account screen.';
}
