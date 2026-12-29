import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_enums.dart';
import '../models/result_summary.dart';
import 'meekz_exception.dart';
import 'app_strings.dart';

/// Sends the request body to the explanation Worker with the caller's
/// Firebase ID token, and returns the decoded JSON answer.
///
/// Injected in tests. The default posts to [AiExplanationClient.endpoint]
/// with `dart:io` [HttpClient].
typedef ExplanationTransport = Future<Object?> Function(
  Map<String, Object?> body,
  String idToken,
);

/// Returns the signed-in user's Firebase ID token, or null if nobody is
/// signed in. Injected in tests.
typedef IdTokenProvider = Future<String?> Function();

/// What the explanation Worker returns after a valid AI explanation.
///
/// [sections] are the AI's three domain sections (after the Worker's 8
/// checks); [explanationText] is the same text joined, for older readers.
/// The referral guidance and disclaimer are the Worker's fixed templates.
/// There is no template explanation: when the AI fails, the Worker answers
/// with an error and [AiExplanationClient.generate] throws. The Worker saves
/// nothing: the app writes the summary to Firestore as the owner.
class AiExplanationResult {
  const AiExplanationResult({
    required this.generatedBy,
    required this.sections,
    required this.explanationText,
    required this.recommendationText,
    required this.disclaimer,
  });

  final SummaryGenerator generatedBy;
  final DomainExplanations sections;
  final String explanationText;
  final String recommendationText;
  final String disclaimer;
}

/// Thin client for the Cloudflare explanation Worker
/// (`explanation_worker/`).
///
/// It only ever sends a classification ID, a session ID and a language, plus
/// the user's Firebase ID token so the Worker can check who is asking. The
/// Worker reads the result itself, so no child, school or answer data leaves
/// the device through this call. The AI key lives only in the Worker.
///
/// Every failure (not configured, not signed in, timeout, network, server
/// error, "explanation unavailable", malformed answer) is thrown as a
/// [MeekzException] so the report can show "Explanation unavailable" and
/// "Try again".
class AiExplanationClient {
  AiExplanationClient({
    ExplanationTransport? transport,
    IdTokenProvider? idTokenProvider,
    Uri? endpoint,
    this.timeout = defaultTimeout,
  })  : _transport = transport,
        _idTokenProvider = idTokenProvider,
        _endpoint = endpoint ?? configuredEndpoint;

  /// The Worker must answer within this time, or the report shows
  /// "Explanation unavailable".
  static const Duration defaultTimeout = Duration(seconds: 8);

  /// The Worker address, set at build time with
  /// `--dart-define=MEEKZ_EXPLANATION_URL=https://...workers.dev`.
  /// It is not a secret. Empty means "not configured": the report then shows
  /// "Explanation unavailable".
  static const String endpointSetting = String.fromEnvironment(
    'MEEKZ_EXPLANATION_URL',
  );

  static Uri? get configuredEndpoint {
    if (endpointSetting.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(endpointSetting);
    return uri != null && uri.scheme == 'https' ? uri : null;
  }

  final Duration timeout;
  final ExplanationTransport? _transport;
  final IdTokenProvider? _idTokenProvider;
  final Uri? _endpoint;

  Future<AiExplanationResult> generate({
    required String classificationId,
    String? sessionId,
    LanguageCode language = LanguageCode.en,
  }) async {
    final Object? raw;
    try {
      raw = await _request(<String, Object?>{
        'classificationId': classificationId,
        if (sessionId != null) 'sessionId': sessionId,
        'language': language.value,
      }).timeout(timeout);
    } on TimeoutException {
      throw const MeekzException(
        'The explanation service took too long to respond.',
      );
    } on MeekzException {
      rethrow;
    } catch (_) {
      throw const MeekzException.text(AppText.errorExplanationService);
    }

    return parse(raw);
  }

  // The plain-English messages in this file are for logs and tests only:
  // the report catches every failure and shows "Explanation unavailable"
  // with Try again, in the screening's language (AGENTS.md: no raw errors).

  /// Gets the ID token and sends the request. The whole thing is covered by
  /// [timeout] in [generate].
  Future<Object?> _request(Map<String, Object?> body) async {
    final transport = _transport;
    if (transport == null && _endpoint == null) {
      throw const MeekzException(
        'The explanation service is not configured.',
      );
    }
    final idToken = await (_idTokenProvider ?? _firebaseIdToken)();
    if (idToken == null || idToken.isEmpty) {
      throw const MeekzException.text(AppText.errorSignInFirst);
    }
    if (transport != null) {
      return transport(body, idToken);
    }
    return postJson(_endpoint!, body, idToken, timeout: timeout);
  }

  static Future<String?> _firebaseIdToken() async {
    return FirebaseAuth.instance.currentUser?.getIdToken();
  }

  /// Posts [body] as JSON with `Authorization: Bearer <idToken>` and returns
  /// the decoded JSON answer. Throws a [MeekzException] for any status other
  /// than 200 or a body that is not JSON.
  static Future<Object?> postJson(
    Uri endpoint,
    Map<String, Object?> body,
    String idToken, {
    Duration timeout = defaultTimeout,
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(endpoint);
      request.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $idToken')
        ..contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw MeekzException(
          'The explanation service returned an error (${response.statusCode}).',
        );
      }
      try {
        return jsonDecode(text);
      } on FormatException {
        throw const MeekzException(
          'The explanation service returned an unexpected response.',
        );
      }
    } finally {
      client.close(force: true);
    }
  }

  /// Turns the Worker's JSON answer into an [AiExplanationResult].
  ///
  /// Throws a [MeekzException] if any field is missing or not text, if the
  /// three sections are not all there, or if `generatedBy` is not 'ai'.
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

    if (field('generatedBy') != 'ai') {
      throw const MeekzException(
        'The explanation service returned an unexpected response.',
      );
    }
    final sections = DomainExplanations.fromMap(map['sections']);
    if (sections == null) {
      throw const MeekzException(
        'The explanation service returned an incomplete response.',
      );
    }

    return AiExplanationResult(
      generatedBy: SummaryGenerator.ai,
      sections: sections,
      explanationText: field('explanationText'),
      recommendationText: field('recommendationText'),
      disclaimer: field('disclaimer'),
    );
  }
}
