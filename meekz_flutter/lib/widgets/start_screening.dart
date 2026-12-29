import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/child_profile.dart';
import '../models/screening_session.dart';
import '../services/app_providers.dart';
import '../services/app_router.dart';
import '../services/friendly_error.dart';
import 'meekz_theme.dart';
import 'shared_widgets.dart';
import '../services/app_strings.dart';
import 'app_language_scope.dart';
import '../models/app_enums.dart';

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
        context, context.tr(AppText.startStarting), () async {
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
      title: Text(context.tr(AppText.startOpenTitle)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(openScreeningMessage(context.language, childName, started == null ? null : formatDate(context.language, started), open.domainsCompleted.length)),
          const SizedBox(height: 12),
          Text(context.tr(AppText.startDiscardNote)),
        ],
      ),
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr(AppText.cancel)),
        ),
        TextButton(
          onPressed: () =>
              Navigator.pop(context, _OpenChoice.discardAndStartNew),
          child: Text(context.tr(AppText.startDiscardAndNew)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _OpenChoice.resume),
          child: Text(context.tr(AppText.startResume)),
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
      title: Text(context.tr(AppText.startTitle)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr(AppText.startIntro, {'name': childName})),
            const SizedBox(height: 12),
            for (final point in startScreeningPoints(context.language, childName))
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
          child: Text(context.tr(AppText.cancel)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.tr(AppText.startConfirm)),
        ),
      ],
    ),
  );
  return confirmed == true;
}
/// Explains that consent is needed, with a way to the Account screen.
Future<void> showConsentNeeded(BuildContext context) async {
  final review = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.tr(AppText.consentGateTitle)),
      content: Text(context.tr(AppText.consentGateMessage)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr(AppText.consentGateClose)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.tr(AppText.consentGateReview)),
        ),
      ],
    ),
  );
  if (review == true && context.mounted) {
    context.push(MeekzRoutes.account);
  }
}
/// What the adult confirms before a screening starts.
List<String> startScreeningPoints(LanguageCode language, String name) => [
      for (final key in const [
        AppText.startPoint1,
        AppText.startPoint2,
        AppText.startPoint3,
      ])
        appText(language, key, {'name': name}),
    ];

/// The message about an unfinished screening; [date] may be unknown.
String openScreeningMessage(
        LanguageCode language, String name, String? date, int done) =>
    date == null
        ? appText(language, AppText.startOpenMessage,
            {'name': name, 'done': '$done'})
        : appText(language, AppText.startOpenMessageOn,
            {'name': name, 'date': date, 'done': '$done'});
