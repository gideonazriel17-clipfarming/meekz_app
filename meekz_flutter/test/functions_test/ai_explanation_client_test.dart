import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meekz/meekz_backend.dart';

void main() {
  const token = 'test-id-token';

  Map<String, Object?> validAnswer({String generatedBy = 'ai'}) {
    return <String, Object?>{
      'generatedBy': generatedBy,
      'explanationText': 'A short, calm explanation.',
      'recommendationText': 'Continue everyday learning activities.',
      'disclaimer': meekzRequiredDisclaimer,
    };
  }

  /// A client with a fake transport that records what it was sent.
  AiExplanationClient clientWith({
    required Future<Object?> Function(Map<String, Object?>, String) transport,
    Future<String?> Function()? idTokenProvider,
    Duration timeout = AiExplanationClient.defaultTimeout,
  }) {
    return AiExplanationClient(
      transport: transport,
      idTokenProvider: idTokenProvider ?? () async => token,
      timeout: timeout,
    );
  }

  group('SummaryGenerator.ai', () {
    test('has the Firestore value "ai"', () {
      expect(SummaryGenerator.ai.value, 'ai');
      expect(SummaryGeneratorFirestore.fromValue('ai'), SummaryGenerator.ai);
    });

    test('existing values and the safe default are unchanged', () {
      expect(SummaryGenerator.ruleBased.value, 'rule_based');
      expect(SummaryGenerator.template.value, 'template');
      expect(
        SummaryGeneratorFirestore.fromValue('something_else'),
        SummaryGenerator.template,
      );
    });
  });

  group('AiExplanationClient.parse', () {
    test('reads a valid AI answer', () {
      final result = AiExplanationClient.parse(validAnswer());

      expect(result.generatedBy, SummaryGenerator.ai);
      expect(result.explanationText, 'A short, calm explanation.');
      expect(
        result.recommendationText,
        'Continue everyday learning activities.',
      );
      expect(result.disclaimer, meekzRequiredDisclaimer);
    });

    test('reads a template answer from the Worker fallback', () {
      final result = AiExplanationClient.parse(
        validAnswer(generatedBy: 'template'),
      );

      expect(result.generatedBy, SummaryGenerator.template);
    });

    test('rejects anything that is not a map', () {
      for (final bad in <Object?>[null, 'text', 42, <String>['a']]) {
        expect(
          () => AiExplanationClient.parse(bad),
          throwsA(isA<MeekzException>()),
        );
      }
    });

    test('rejects missing, empty or non-text fields', () {
      for (final key in <String>[
        'generatedBy',
        'explanationText',
        'recommendationText',
        'disclaimer',
      ]) {
        final missing = validAnswer()..remove(key);
        expect(
          () => AiExplanationClient.parse(missing),
          throwsA(isA<MeekzException>()),
          reason: 'missing $key',
        );

        final empty = validAnswer()..[key] = '   ';
        expect(
          () => AiExplanationClient.parse(empty),
          throwsA(isA<MeekzException>()),
          reason: 'empty $key',
        );

        final wrongType = validAnswer()..[key] = 123;
        expect(
          () => AiExplanationClient.parse(wrongType),
          throwsA(isA<MeekzException>()),
          reason: 'non-text $key',
        );
      }
    });

    test('accepts only "ai" or "template" as generatedBy', () {
      for (final value in <String>['rule_based', 'AI', 'other']) {
        expect(
          () => AiExplanationClient.parse(validAnswer(generatedBy: value)),
          throwsA(isA<MeekzException>()),
          reason: value,
        );
      }
    });
  });

  group('AiExplanationClient.generate', () {
    test('sends only the classification ID and the language, with the token',
        () async {
      Map<String, Object?>? sent;
      String? sentToken;
      final client = clientWith(
        transport: (body, idToken) async {
          sent = body;
          sentToken = idToken;
          return validAnswer();
        },
      );

      final result = await client.generate(
        classificationId: 'classification_1',
        language: LanguageCode.ms,
      );

      expect(sent, <String, Object?>{
        'classificationId': 'classification_1',
        'language': 'ms',
      });
      expect(sentToken, token);
      expect(result.generatedBy, SummaryGenerator.ai);
    });

    test('defaults to English', () async {
      Map<String, Object?>? sent;
      final client = clientWith(
        transport: (body, idToken) async {
          sent = body;
          return validAnswer();
        },
      );

      await client.generate(classificationId: 'classification_1');

      expect(sent!['language'], 'en');
    });

    test('nobody signed in: fails without calling the Worker', () async {
      for (final missing in <String?>[null, '']) {
        var called = false;
        final client = clientWith(
          idTokenProvider: () async => missing,
          transport: (body, idToken) async {
            called = true;
            return validAnswer();
          },
        );

        await expectLater(
          client.generate(classificationId: 'classification_1'),
          throwsA(isA<MeekzException>()),
        );
        expect(called, isFalse);
      }
    });

    test('not configured: fails at once so the template is used', () async {
      final client = AiExplanationClient(idTokenProvider: () async => token);

      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(
          isA<MeekzException>().having(
            (error) => error.message,
            'message',
            contains('not configured'),
          ),
        ),
      );
    });

    test('the Worker address is unset in tests and must be https', () {
      expect(AiExplanationClient.endpointSetting, isEmpty);
      expect(AiExplanationClient.configuredEndpoint, isNull);
    });

    test('turns a timeout into a MeekzException', () async {
      final client = clientWith(
        timeout: const Duration(milliseconds: 50),
        transport: (body, idToken) => Completer<Object?>().future,
      );

      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(
          isA<MeekzException>().having(
            (error) => error.message,
            'message',
            contains('too long'),
          ),
        ),
      );
    });

    test('a slow token refresh also counts towards the timeout', () async {
      final client = clientWith(
        timeout: const Duration(milliseconds: 50),
        idTokenProvider: () => Completer<String?>().future,
        transport: (body, idToken) async => validAnswer(),
      );

      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(isA<MeekzException>()),
      );
    });

    test('turns any failure into a MeekzException', () async {
      final client = clientWith(
        transport: (body, idToken) async => throw Exception('network down'),
      );

      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(isA<MeekzException>()),
      );
    });

    test('turns a malformed answer into a MeekzException', () async {
      final client = clientWith(transport: (body, idToken) async => null);

      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(isA<MeekzException>()),
      );
    });

    test('uses an 8 second default timeout', () {
      expect(AiExplanationClient.defaultTimeout, const Duration(seconds: 8));
      expect(AiExplanationClient().timeout, const Duration(seconds: 8));
    });
  });

  group('HTTP (local test server, no internet)', () {
    late HttpServer server;
    late Uri endpoint;
    late List<Map<String, Object?>> received;
    late int replyStatus;
    late String replyBody;

    setUp(() async {
      received = [];
      replyStatus = 200;
      replyBody = jsonEncode(validAnswer());
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      endpoint = Uri.parse('http://127.0.0.1:${server.port}/');
      server.listen((request) async {
        final text = await utf8.decoder.bind(request).join();
        received.add({
          'method': request.method,
          'authorization':
              request.headers.value(HttpHeaders.authorizationHeader),
          'contentType': request.headers.contentType?.mimeType,
          'body': text,
        });
        request.response
          ..statusCode = replyStatus
          ..write(replyBody);
        await request.response.close();
      });
    });

    tearDown(() => server.close(force: true));

    test('posts JSON with the Bearer token and reads the answer', () async {
      final client = AiExplanationClient(
        endpoint: endpoint,
        idTokenProvider: () async => token,
      );

      final result = await client.generate(
        classificationId: 'classification_1',
        language: LanguageCode.zh,
      );

      expect(result.generatedBy, SummaryGenerator.ai);
      expect(received, hasLength(1));
      expect(received.single['method'], 'POST');
      expect(received.single['authorization'], 'Bearer $token');
      expect(received.single['contentType'], 'application/json');
      expect(
        jsonDecode(received.single['body']! as String),
        <String, Object?>{'classificationId': 'classification_1', 'language': 'zh'},
      );
    });

    test('any status other than 200 becomes a MeekzException', () async {
      for (final status in <int>[400, 401, 404, 422, 500, 503]) {
        replyStatus = status;
        replyBody = jsonEncode({
          'error': {'code': 'x', 'message': 'y'},
        });
        await expectLater(
          AiExplanationClient.postJson(endpoint, {'a': 1}, token),
          throwsA(isA<MeekzException>()),
          reason: '$status',
        );
      }
    });

    test('a body that is not JSON becomes a MeekzException', () async {
      replyBody = '<html>gateway error</html>';
      await expectLater(
        AiExplanationClient.postJson(endpoint, {'a': 1}, token),
        throwsA(isA<MeekzException>()),
      );
    });

    test('an unreachable Worker becomes a MeekzException', () async {
      await server.close(force: true);
      final client = AiExplanationClient(
        endpoint: endpoint,
        idTokenProvider: () async => token,
        timeout: const Duration(seconds: 2),
      );
      await expectLater(
        client.generate(classificationId: 'classification_1'),
        throwsA(isA<MeekzException>()),
      );
    });
  });

  group('ResultSummaryService.buildSummaryDocument', () {
    Map<String, Object> build(SummaryGenerator generatedBy) {
      return ResultSummaryService.buildSummaryDocument(
        summaryId: 'summary_1',
        userId: 'user_1',
        sessionId: 'session_1',
        childId: 'child_1',
        result: AiExplanationResult(
          generatedBy: generatedBy,
          explanationText: 'Explanation.',
          recommendationText: 'Guidance.',
          disclaimer: meekzRequiredDisclaimer,
        ),
      );
    }

    test('saves exactly the fields the Firestore rules expect', () {
      expect(build(SummaryGenerator.ai), <String, Object>{
        'summaryId': 'summary_1',
        'sessionId': 'session_1',
        'childId': 'child_1',
        'userId': 'user_1',
        'explanationText': 'Explanation.',
        'recommendationText': 'Guidance.',
        'generatedBy': 'ai',
        'disclaimer': meekzRequiredDisclaimer,
      });
    });

    test('records a Worker template answer as "template"', () {
      expect(build(SummaryGenerator.template)['generatedBy'], 'template');
    });
  });
}
