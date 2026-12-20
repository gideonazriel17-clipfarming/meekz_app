import 'package:cloud_firestore/cloud_firestore.dart';

import '../classification/risk_classification_service.dart';
import '../models/app_enums.dart';
import '../models/result_summary.dart';
import '../models/risk_classification.dart';
import 'ai_explanation_client.dart';
import 'firestore_paths.dart';
import 'meekz_exception.dart';
import 'template_explanation_service.dart';

class ResultSummaryService {
  ResultSummaryService({
    FirebaseFirestore? firestore,
    RiskClassificationService? riskClassificationService,
    AiExplanationClient? aiExplanationClient,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _riskClassificationService = riskClassificationService ??
            RiskClassificationService(firestore: firestore),
        _aiExplanationClient = aiExplanationClient ?? AiExplanationClient();

  final FirebaseFirestore _firestore;
  final RiskClassificationService _riskClassificationService;
  final AiExplanationClient _aiExplanationClient;

  CollectionReference<Map<String, dynamic>> get _summaries =>
      _firestore.collection(FirestorePaths.resultSummaries);

  /// Asks the explanation Worker for a summary, saves it as the owner and
  /// returns it.
  ///
  /// The Worker answers with either an AI explanation (after its safety
  /// filter) or its own template text, plus template referral guidance and
  /// disclaimer. It saves nothing, so the app writes the summary here. If the
  /// Worker cannot be reached in time, its answer is wrong, the AI text fails
  /// the local safety check, or the save is refused, this falls back to the
  /// local template summary, so the report screen always has something safe
  /// to show.
  Future<ResultSummary> generateSummary({
    required String userId,
    required String sessionId,
    required String classificationId,
    LanguageCode language = LanguageCode.en,
  }) async {
    try {
      final classification = await _getClassification(
        userId: userId,
        classificationId: classificationId,
      );
      final result = await _aiExplanationClient.generate(
        classificationId: classificationId,
        language: language,
      );
      // Second, local check on the AI-written text (the Worker has already
      // run the full safety filter). Guidance and disclaimer are templates.
      assertSafeText(result.explanationText);

      final doc = _summaries.doc();
      await doc.set({
        ...buildSummaryDocument(
          summaryId: doc.id,
          userId: userId,
          sessionId: sessionId,
          childId: classification.childId,
          result: result,
        ),
        'createdAt': FieldValue.serverTimestamp(),
      });
      final snapshot = await doc.get();
      return ResultSummary.fromFirestore(snapshot.data()!);
    } catch (_) {
      // Fall through to the local template below.
    }

    return generateTemplateSummary(
      userId: userId,
      sessionId: sessionId,
      classificationId: classificationId,
      language: language,
    );
  }

  Future<ResultSummary> generateTemplateSummary({
    required String userId,
    required String sessionId,
    required String classificationId,
    LanguageCode language = LanguageCode.en,
  }) async {
    final classification = await _getClassification(
      userId: userId,
      classificationId: classificationId,
    );
    final template = const TemplateExplanationService().build(
      classification: classification,
      language: language,
    );

    final doc = _summaries.doc();
    await doc.set({
      'summaryId': doc.id,
      'sessionId': sessionId,
      'childId': classification.childId,
      'userId': userId,
      'explanationText': template.explanationText,
      'recommendationText': template.recommendationText,
      'generatedBy': SummaryGenerator.template.value,
      'disclaimer': template.disclaimer,
      'createdAt': FieldValue.serverTimestamp(),
    });

    final snapshot = await doc.get();
    return ResultSummary.fromFirestore(snapshot.data()!);
  }

  Future<ResultSummary?> getSummaryForSession({
    required String userId,
    required String sessionId,
  }) async {
    final snapshot = await _summaries
        .where('userId', isEqualTo: userId)
        .where('sessionId', isEqualTo: sessionId)
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    // Newest first, so a regenerated summary replaces the older one on the
    // report. Sorted here instead of orderBy, so no Firestore index is
    // needed. A missing createdAt (write not yet confirmed) is newest.
    final summaries = snapshot.docs
        .map((doc) => ResultSummary.fromFirestore(doc.data()))
        .toList()
      ..sort((a, b) {
        final x = a.createdAt;
        final y = b.createdAt;
        if (x == null || y == null) {
          return x == y ? 0 : (x == null ? -1 : 1);
        }
        return y.compareTo(x);
      });
    return summaries.first;
  }

  Future<ResultSummary> regenerateTemplateSummary({
    required String userId,
    required String sessionId,
    LanguageCode language = LanguageCode.en,
  }) async {
    final classification = await _riskClassificationService
        .getClassificationForSession(userId: userId, sessionId: sessionId);

    if (classification == null) {
      throw const MeekzException(
        'A rule-based classification is required before generating a summary.',
      );
    }

    return generateTemplateSummary(
      userId: userId,
      sessionId: sessionId,
      classificationId: classification.classificationId,
      language: language,
    );
  }

  /// The fields saved to resultSummaries for a Worker answer (createdAt is
  /// added by the caller). Only the explanation may come from the AI; the
  /// referral guidance and disclaimer are the Worker's templates.
  /// `generatedBy` is stored for logging only and is never shown to users.
  static Map<String, Object> buildSummaryDocument({
    required String summaryId,
    required String userId,
    required String sessionId,
    required String childId,
    required AiExplanationResult result,
  }) {
    return {
      'summaryId': summaryId,
      'sessionId': sessionId,
      'childId': childId,
      'userId': userId,
      'explanationText': result.explanationText,
      'recommendationText': result.recommendationText,
      'generatedBy': result.generatedBy.value,
      'disclaimer': result.disclaimer,
    };
  }

  static String buildExplanationText({
    required RiskClassification classification,
    LanguageCode language = LanguageCode.en,
  }) {
    return TemplateExplanationService.buildExplanationText(
      overallIndicator: classification.overallIndicator,
      reliabilityFlag: classification.reliabilityFlag,
      language: language,
    );
  }

  static String buildRecommendationText({
    required RiskClassification classification,
    LanguageCode language = LanguageCode.en,
  }) {
    return TemplateExplanationService.buildRecommendationText(
      overallIndicator: classification.overallIndicator,
      reliabilityFlag: classification.reliabilityFlag,
      language: language,
    );
  }

  static void assertSafeText(String text) {
    TemplateExplanationService.assertSafeText(text);
  }

  Future<RiskClassification> _getClassification({
    required String userId,
    required String classificationId,
  }) async {
    final snapshot = await _firestore
        .collection(FirestorePaths.riskClassifications)
        .doc(classificationId)
        .get();
    final data = snapshot.data();

    if (data == null || data['userId'] != userId) {
      throw const MeekzException('Rule-based classification was not found.');
    }

    return RiskClassification.fromFirestore(data);
  }
}
