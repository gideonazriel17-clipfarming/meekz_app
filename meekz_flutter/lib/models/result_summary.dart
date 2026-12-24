import 'app_disclaimer.dart';
import 'app_enums.dart';
import 'firestore_date.dart';

/// The AI explanation, one short section per domain (22 Dec 2026).
class DomainExplanations {
  const DomainExplanations({
    required this.literacy,
    required this.numeracy,
    required this.attention,
  });

  final String literacy;
  final String numeracy;
  final String attention;

  String forDomain(ScreeningDomain domain) => switch (domain) {
        ScreeningDomain.literacy => literacy,
        ScreeningDomain.numeracy => numeracy,
        ScreeningDomain.attention => attention,
      };

  Map<String, String> toMap() => {
        'literacy': literacy,
        'numeracy': numeracy,
        'attention': attention,
      };

  /// Null unless [value] is a map with all three sections as non-empty text.
  static DomainExplanations? fromMap(Object? value) {
    if (value is! Map) return null;
    String? text(String key) {
      final v = value[key];
      return v is String && v.trim().isNotEmpty ? v : null;
    }

    final literacy = text('literacy');
    final numeracy = text('numeracy');
    final attention = text('attention');
    if (literacy == null || numeracy == null || attention == null) return null;
    return DomainExplanations(
        literacy: literacy, numeracy: numeracy, attention: attention);
  }
}

class ResultSummary {
  const ResultSummary({
    required this.summaryId,
    required this.sessionId,
    required this.childId,
    required this.userId,
    required this.explanationText,
    required this.recommendationText,
    required this.generatedBy,
    required this.disclaimer,
    required this.createdAt,
    this.domainExplanations,
    this.classificationId,
  });

  final String summaryId;
  final String sessionId;
  final String childId;
  final String userId;
  final String explanationText;
  final String recommendationText;
  final SummaryGenerator generatedBy;
  final String disclaimer;
  final DateTime? createdAt;

  /// The three AI sections; null for summaries saved before 22 Dec 2026,
  /// which have one [explanationText] only.
  final DomainExplanations? domainExplanations;

  /// The classification the explanation was written for (new summaries).
  final String? classificationId;

  factory ResultSummary.fromFirestore(Map<String, dynamic> data) {
    return ResultSummary(
      summaryId: data['summaryId'] as String,
      sessionId: data['sessionId'] as String,
      childId: data['childId'] as String,
      userId: data['userId'] as String,
      explanationText: data['explanationText'] as String,
      recommendationText: data['recommendationText'] as String,
      generatedBy: SummaryGeneratorFirestore.fromValue(
        data['generatedBy'] as String,
      ),
      disclaimer: data['disclaimer'] as String? ?? meekzRequiredDisclaimer,
      createdAt: dateTimeFromFirestore(data['createdAt']),
      domainExplanations: DomainExplanations.fromMap(data['domainExplanations']),
      classificationId: data['classificationId'] as String?,
    );
  }
}
