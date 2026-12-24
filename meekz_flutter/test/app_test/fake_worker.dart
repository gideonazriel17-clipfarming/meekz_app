import 'dart:async';

import 'package:meekz/services/ai_explanation_client.dart';
import 'package:meekz/services/meekz_exception.dart';

/// Three valid sections, per language, as the Worker would return them.
const workerSections = <String, Map<String, String>>{
  'en': {
    'literacy': 'The literacy-related indicator is low. The child answered most items correctly.',
    'numeracy': 'The numeracy-related indicator is low. Answers came at a steady pace.',
    'attention': 'The attention-related task behaviour indicator is low. Stars were tapped calmly.',
  },
  'zh': {
    'literacy': '读写相关指标为较低。孩子答对了大部分题目。',
    'numeracy': '数字相关指标为较低。作答节奏平稳。',
    'attention': '注意力相关任务行为指标为较低。孩子平稳地点了星星。',
  },
};

/// A stand-in for the explanation Worker. By default it answers like the
/// real Worker after a valid AI explanation; set [fail] or [hang] to test
/// "Explanation unavailable".
class FakeWorker {
  int calls = 0;
  Map<String, Object?>? lastBody;
  bool fail = false;
  bool hang = false;
  Map<String, String>? sectionsOverride;

  AiExplanationClient client() => AiExplanationClient(
        idTokenProvider: () async => 'test-token',
        transport: (body, idToken) async {
          calls++;
          lastBody = body;
          if (hang) {
            return Completer<Object?>().future; // never answers
          }
          if (fail) {
            throw const MeekzException('The explanation service returned an error (503).');
          }
          final language = body['language'] as String? ?? 'en';
          final sections = sectionsOverride ?? workerSections[language] ?? workerSections['en']!;
          return <String, Object?>{
            'generatedBy': 'ai',
            'sections': sections,
            'explanationText': sections.values.join(' '),
            'recommendationText': 'Worker guidance.',
            'disclaimer': 'Worker disclaimer.',
          };
        },
      );
}
