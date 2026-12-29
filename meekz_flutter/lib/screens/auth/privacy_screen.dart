import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/app_router.dart';
import '../../services/data_deletion_service.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/app_strings.dart';
import '../../widgets/app_language_scope.dart';

/// What Meekz is, what it stores, what the AI explanation receives, and
/// the adult's choices. Readable before signing up.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        title: Text(context.tr(AppText.privacyTitle)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: context.tr(AppText.back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(MeekzRoutes.auth),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          for (final (heading, body) in privacySections) ...[
            Text(context.tr(heading), style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              context.tr(body,
                  {'days': '${DataDeletionService.recycleBinDays}'}),
              style: text.bodyMedium,
            ),
            const SizedBox(height: 18),
          ],
          DisclaimerBanner(text: requiredDisclaimerText(context.language)),
        ],
      ),
    );
  }
}

/// The privacy page sections, in order: (heading, body).
const privacySections = [
  (AppText.privacyWhatHeading, AppText.privacyWhatBody),
  (AppText.privacyStoredHeading, AppText.privacyStoredBody),
  (AppText.privacyWhereHeading, AppText.privacyWhereBody),
  (AppText.privacyExplanationHeading, AppText.privacyExplanationBody),
  (AppText.privacyKeptHeading, AppText.privacyKeptBody),
  (AppText.privacyChoicesHeading, AppText.privacyChoicesBody),
];
