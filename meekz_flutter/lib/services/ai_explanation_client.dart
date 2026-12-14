import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';

import '../models/app_enums.dart';
import 'meekz_exception.dart';

/// Calls the backend and returns whatever it answered.
///
/// Injected in tests. The default calls the `generateExplanation` Cloud
/// Function.
typedef ExplanationCallable = Future<Object?> Function(
  Map<String, Object?> data,
);

/// What the `generateExplanation` Cloud Function returns.
///
/// The function has already saved this summary to Firestore (`summaryId`)
/// after running the AI text through the safety filter. [generatedBy] is
/// [SummaryGenerator.ai] when the AI wrote the explanation and
/// [SummaryGenerator.template] when the server used its fallback template.
class AiExplanationResult {
  const AiExplanationResult({
    required this.summaryId,
    required this.generatedBy,
    required this.explanationText,
    required this.recommendationText,
    required this.disclaimer,
  });

  final String summaryId;
  final SummaryGenerator generatedBy;
  final String explanationText;
  final String recommendationText;
  final String disclaimer;
}

/// Thin client for the `generateExplanation` Cloud Function.
///
/// It only ever sends a classification ID and a language. The server reads
/// the result itself, so no child, school or answer data leaves the device
/// through this call.
///
/// Every failure (timeout, network, server error, malformed answer) is thrown
/// as a [MeekzException] so the caller can fall back to the local template.
class AiExplanationClient {
  AiExplanationClient({
    ExplanationCallable? callable,
    this.timeout = defaultTimeout,
  }) : _callable = callable;

  /// The AI must answer within this time or the template is used instead.
  static const Duration defaultTimeout = Duration(seconds: 8);

  static const String functionName = 'generateExplanation';

  /// Must match the region set in functions/index.js (next to the database).
  static const String functionsRegion = 'asia-southeast1';

  final Duration timeout;
  final ExplanationCallable? _callable;

  Future<AiExplanationResult> generate({
    required String classificationId,
    LanguageCode language = LanguageCode.en,
  }) async {
    final Object? raw;
    try {
      raw = await _call({
        'classificationId': classificationId,
        'language': language.value,
      }).timeout(timeout);
    } on TimeoutException {
      throw const MeekzException(
        'The explanation service took too long to respond.',
      );
    } on FirebaseFunctionsException catch (error) {
      throw MeekzException(
        'The explanation service returned an error (${error.code}).',
      );
    } catch (_) {
      throw const MeekzException('The explanation service is unavailable.');
    }

    return parse(raw);
  }

  Future<Object?> _call(Map<String, Object?> data) {
    final injected = _callable;
    if (injected != null) {
      return injected(data);
    }
    return _callFirebase(data);
  }

  static Future<Object?> _callFirebase(Map<String, Object?> data) async {
    final callable = FirebaseFunctions.instanceFor(region: functionsRegion)
        .httpsCallable(
      functionName,
      options: HttpsCallableOptions(timeout: defaultTimeout),
    );
    final result = await callable.call<Object?>(data);
    return result.data;
  }

  /// Turns the raw callable answer into an [AiExplanationResult].
  ///
  /// Throws a [MeekzException] if any field is missing or not text.
  static AiExplanationResult parse(Object? raw) {
    if (raw is! Map) {
      throw const MeekzException(
        'The explanation service returned an unexpected response.',
      );
    }
    final map = raw;

    String field(String key) {
      final value = map[key];
      if (value is! String || value.trim().isEmpty) {
        throw const MeekzException(
          'The explanation service returned an incomplete response.',
        );
      }
      return value;
    }

    return AiExplanationResult(
      summaryId: field('summaryId'),
      generatedBy: SummaryGeneratorFirestore.fromValue(field('generatedBy')),
      explanationText: field('explanationText'),
      recommendationText: field('recommendationText'),
      disclaimer: field('disclaimer'),
    );
  }
}
