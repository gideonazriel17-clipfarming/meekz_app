import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'services/app_router.dart';
import 'widgets/meekz_theme.dart';
import 'services/app_providers.dart';
import 'services/language_preference.dart';
import 'widgets/app_language_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Lock to portrait for child-facing screens
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  // The interface language picked earlier on this phone (English if none).
  final savedLanguage = await LanguagePreference().load();

  runApp(ProviderScope(
    overrides: [
      if (savedLanguage != null)
        selectedLanguageProvider.overrideWith((ref) => savedLanguage),
    ],
    child: const MeekzApp(),
  ));
}

class MeekzApp extends ConsumerWidget {
  const MeekzApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final language = ref.watch(selectedLanguageProvider);

    return MaterialApp.router(
      title: 'Meekz',
      debugShowCheckedModeBanner: false,
      theme: buildMeekzTheme(),
      routerConfig: router,
      // Every page and dialog reads the interface language from here.
      builder: (context, child) =>
          AppLanguageScope(language: language, child: child!),
    );
  }
}
