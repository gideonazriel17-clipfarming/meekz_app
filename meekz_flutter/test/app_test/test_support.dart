// Shared helpers for widget tests of the app screens (tests only).

import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
// The screens use google_fonts (Quicksand), which tries to download fonts
// and fails inside tests. Its documented test hook lets us point it at a
// local font file instead, so the screens can be tested unchanged.
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as google_fonts;
import 'package:meekz/services/app_providers.dart';
import 'package:meekz/services/app_router.dart';
import 'package:meekz/services/auth_service.dart';
import 'package:meekz/widgets/meekz_theme.dart';

import 'fake_firestore.dart';

const _weights = ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold'];

class _QuicksandManifest implements AssetManifest {
  @override
  List<String> listAssets() =>
      [for (final w in _weights) 'test_fonts/Quicksand-$w.ttf'];

  @override
  List<AssetMetadata>? getAssetVariants(String key) => null;
}

/// Serves Roboto from the Flutter SDK whenever a screen asks for Quicksand;
/// every other asset is served from the test build, as Flutter normally
/// does. Call once in setUpAll: it also loads every weight up front, so no
/// font finishes loading after a test has ended.
Future<void> useLocalFontsForGoogleFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable)
          .parent
          .parent
          .parent
          .parent
          .parent
          .parent
          .path;
  var font = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
  if (!font.existsSync()) {
    font = File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/roboto-regular.ttf');
  }
  final fontBytes = font.readAsBytesSync();
  final assets = Platform.environment['UNIT_TEST_ASSETS'];
  google_fonts.assetManifest = _QuicksandManifest();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler('flutter/assets', (message) {
    final key = utf8.decode(message!.buffer
        .asUint8List(message.offsetInBytes, message.lengthInBytes));
    if (key.startsWith('test_fonts/')) {
      return SynchronousFuture(ByteData.sublistView(fontBytes));
    }
    final file = File('$assets/${Uri.decodeFull(key)}');
    if (assets == null || !file.existsSync()) {
      return SynchronousFuture(null);
    }
    return SynchronousFuture(ByteData.sublistView(file.readAsBytesSync()));
  });
  for (final weight in [300, 400, 500, 600, 700]) {
    GoogleFonts.quicksand(fontWeight: FontWeight.values[weight ~/ 100 - 1]);
  }
  await GoogleFonts.pendingFonts();
}

/// A phone-sized screen (Galaxy A26: 1080 × 2340, ratio 2.625).
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// A signed-in adult, as far as the screens are concerned.
class FakeUser implements User {
  FakeUser(this.uid, {this.email, this.displayName});

  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records sign-outs instead of calling Firebase.
class FakeAuthService implements AuthService {
  int signOuts = 0;

  @override
  Future<void> logout() async => signOuts++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The running test app: its provider container and router.
class TestApp {
  TestApp(this.container);
  final ProviderContainer container;
  GoRouter get router => container.read(routerProvider);
  FakeAuthService get auth =>
      container.read(authServiceProvider) as FakeAuthService;

  /// The page on top, including pages opened with push.
  String get path {
    final config = router.routerDelegate.currentConfiguration;
    if (config.isEmpty) {
      return config.uri.path;
    }
    final top = config.last;
    return top is ImperativeRouteMatch ? top.matches.uri.path : config.uri.path;
  }
}

/// Starts the real app router on [fs], signed in as [uid] (or signed out if
/// null), and opens [location].
Future<TestApp> pumpMeekz(
  WidgetTester tester,
  FakeFirestore fs, {
  String? uid = 'u1',
  required String location,
  List<Override> overrides = const [],
}) async {
  usePhoneScreen(tester);
  final user = uid == null ? null : FakeUser(uid, email: '$uid@example.test');
  final container = ProviderContainer(overrides: [
    firestoreProvider.overrideWithValue(fs),
    authServiceProvider.overrideWithValue(FakeAuthService()),
    authStateProvider.overrideWith((ref) => Stream.value(user)),
    ...overrides,
  ]);
  addTearDown(container.dispose);
  // Let the auth stream deliver the user before the router is built.
  await container.read(authStateProvider.future);
  final app = TestApp(container);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: Consumer(
      builder: (context, ref, _) => MaterialApp.router(
        theme: buildMeekzTheme(),
        routerConfig: ref.watch(routerProvider),
      ),
    ),
  ));
  app.router.go(location);
  await settle(tester);
  return app;
}

/// Lets the in-memory database answer and the screen redraw. The fake
/// database answers at once, so a few pumps are enough; pumpAndSettle is
/// avoided because loading spinners never settle.
Future<void> settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
