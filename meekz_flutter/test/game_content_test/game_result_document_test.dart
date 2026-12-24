import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/models/app_enums.dart';
import 'package:meekz/services/game_result_service.dart';

Map<String, Object?> _doc({
  double? balancedAccuracy,
  Map<String, Object?>? extraFields,
}) =>
    GameResultService.buildGameResultDocument(
      resultId: 'r1',
      userId: 'u1',
      sessionId: 's1',
      childId: 'c1',
      domain: ScreeningDomain.attention,
      gameType: ' go_no_go ',
      totalQuestions: 30,
      correctAnswers: 21,
      incorrectAnswers: 9,
      averageResponseTimeMs: 420,
      missedPrompts: 0,
      inactivityCount: 0,
      repeatedErrors: 4,
      randomResponseFlag: true,
      completed: true,
      completionRate: 1.0,
      consistencyScore: null,
      balancedAccuracy: balancedAccuracy,
      extraFields: extraFields,
    );

void main() {
  test('accuracy stays plain correct / total (what the classifier scores)', () {
    // Tapping everything: 21 hits + 0 correct rejections out of 30.
    expect(_doc()['accuracy'], 0.7);
  });

  test('balanced accuracy is stored as its own field when given', () {
    final doc = _doc(balancedAccuracy: 0.5);
    expect(doc['balancedAccuracy'], 0.5);
    expect(doc['accuracy'], 0.7); // unchanged: balanced accuracy is unscored
  });

  test('no balancedAccuracy field for games that do not compute it', () {
    expect(_doc().containsKey('balancedAccuracy'), isFalse);
  });

  test('both accuracies are rounded to 4 decimal places', () {
    expect(_doc(balancedAccuracy: 2 / 3)['balancedAccuracy'], 0.6667);
  });

  test('the document has exactly the fields saveGameResult has always written',
      () {
    expect(_doc().keys.toSet(), {
      'resultId',
      'sessionId',
      'childId',
      'userId',
      'domain',
      'gameType',
      'totalQuestions',
      'correctAnswers',
      'incorrectAnswers',
      'accuracy',
      'averageResponseTimeMs',
      'missedPrompts',
      'inactivityCount',
      'repeatedErrors',
      'randomResponseFlag',
      'completed',
      'completionRate',
      'consistencyScore',
    });
    expect(_doc()['domain'], 'attention');
    expect(_doc()['gameType'], 'go_no_go');
  });

  group('extra (unscored) fields from the tap-target games', () {
    test('are added next to the existing fields, which do not change', () {
      final doc = _doc(extraFields: {
        'gameDesign': 'tap_target_v1',
        'errorTypeCounts': {'letter_reversal': 1},
        'responseTimesMs': [1200, 900],
      });
      expect(doc['gameDesign'], 'tap_target_v1');
      expect(doc['errorTypeCounts'], {'letter_reversal': 1});
      expect(doc['responseTimesMs'], [1200, 900]);
      expect(doc['accuracy'], 0.7);
      expect(doc['incorrectAnswers'], 9);
    });

    test('can never replace a scored or identifying field', () {
      for (final key in ['accuracy', 'incorrectAnswers', 'userId', 'domain']) {
        expect(() => _doc(extraFields: {key: 0}), throwsArgumentError,
            reason: key);
      }
    });

    test('no extra fields means the same document as before', () {
      expect(_doc(extraFields: const {}).keys.toSet(), _doc().keys.toSet());
    });
  });
}
