// Shared helpers for widget tests of the app screens (tests only).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// The screens use google_fonts (Quicksand), which tries to download fonts
// and fails inside tests. Its documented test hook lets us point it at a
// local font file instead, so the screens can be tested unchanged.
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as google_fonts;

const _weights = ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold'];

class _QuicksandManifest implements AssetManifest {
  @override
  List<String> listAssets() =>
      [for (final w in _weights) 'test_fonts/Quicksand-$w.ttf'];

  @override
  List<AssetMetadata>? getAssetVariants(String key) => null;
}

/// Serves Roboto from the Flutter SDK whenever a screen asks for Quicksand.
/// Call once in setUpAll.
void useLocalFontsForGoogleFonts() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = Platform.environment['FLUTTER_ROOT'] ?? 'D:/flutter/flutter';
  final bytes = File('$root/bin/cache/artifacts/material_fonts/roboto-regular.ttf')
      .readAsBytesSync();
  google_fonts.assetManifest = _QuicksandManifest();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler('flutter/assets', (message) async {
    final key = const Utf8Codec().decode(message!.buffer
        .asUint8List(message.offsetInBytes, message.lengthInBytes));
    if (key.startsWith('test_fonts/')) {
      return ByteData.sublistView(bytes);
    }
    return null;
  });
}

/// A phone-sized screen (Galaxy A26: 1080 × 2340, ratio 2.625).
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}
