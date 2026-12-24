import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/app_disclaimer.dart';
import '../../services/app_router.dart';
import '../../services/data_deletion_service.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';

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
        title: const Text(PrivacyText.title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: PrivacyText.back,
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(MeekzRoutes.auth),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          for (final section in PrivacyText.sections.entries) ...[
            Text(section.key, style: text.titleMedium),
            const SizedBox(height: 4),
            Text(section.value, style: text.bodyMedium),
            const SizedBox(height: 18),
          ],
          const DisclaimerBanner(text: meekzRequiredDisclaimer),
        ],
      ),
    );
  }
}

/// Text for the privacy page (gathered here for localisation later).
abstract final class PrivacyText {
  static const title = 'Privacy and about Meekz';
  static const link = 'Privacy and about Meekz';
  static const back = 'Back';

  static const sections = {
    'What Meekz is': 'Meekz is a screening prototype for children aged 6 '
        'to 8, built for a university final-year project. Short game-like '
        'activities give preliminary indicators for literacy, numeracy '
        'and attention-related task behaviour. Each indicator is low, '
        'moderate, high or inconclusive. They come from fixed rules in the '
        'app, not from AI. A moderate or high indicator is a prompt for '
        'further observation by a qualified professional.',
    'What is stored': 'Your name, email address, role and consent choice. '
        'For each child: the name or nickname you enter, age, preferred '
        'language, and gender and school year if you add them. For each '
        'screening: the answers and response times from the activities, '
        'the indicators worked out from them, and the written '
        'explanation.',
    'Where it is stored': 'In Google Firebase (Cloud Firestore), linked to '
        'your account. In the app, only you can see or change it. The '
        'project developer can access the database to maintain it.',
    'The written explanation': 'To write a plain-language explanation '
        'for each area, Meekz sends only the indicator levels, the '
        'reliability level, counts from the activities (for example how '
        'many answers were correct, skipped or slow, and how many stars '
        'were tapped) and the report language, through Meekz\'s own '
        'server, to an AI service. The child\'s name, age and school and '
        'your details are never sent. The AI only explains the result; it '
        'does not decide it. If the AI is not available, the report shows '
        '"Explanation unavailable" and you can try again; the indicators '
        'and referral guidance prompts are always shown.',
    'How long it is kept': 'Until you delete it. A child profile moved to '
        'the Recycle Bin is deleted permanently '
        '${DataDeletionService.recycleBinDays} days later; Meekz does this '
        'the next time you open the Recycle Bin.',
    'Your choices': 'You can edit a child profile, move it to the Recycle '
        'Bin, or delete it permanently with all its results. On the '
        'Account screen you can withdraw consent (new screenings are then '
        'paused), delete all data, or delete your account with all data.',
  };
}
