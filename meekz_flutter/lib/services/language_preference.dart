import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_enums.dart';
import 'app_providers.dart';

/// Remembers the interface language on this phone, so the app opens in the
/// language the adult picked at onboarding or on the Account screen.
///
/// Stored with shared_preferences (already a dependency), only on the phone:
/// it is a display setting, not personal data, and it is never sent to
/// Firestore or to the AI service.
class LanguagePreference {
  static const storageKey = 'interfaceLanguage';

  /// The saved language, or null if none was saved (or it could not be
  /// read; the app then opens in English).
  Future<LanguageCode?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(storageKey);
      return value == null ? null : LanguageCodeFirestore.fromValue(value);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(LanguageCode language) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, language.value);
    } catch (_) {
      // Not saving only means the app opens in English next time.
    }
  }
}

final languagePreferenceProvider =
    Provider<LanguagePreference>((ref) => LanguagePreference());

/// Switches the interface language now and remembers it on this phone.
Future<void> setInterfaceLanguage(WidgetRef ref, LanguageCode language) async {
  ref.read(selectedLanguageProvider.notifier).state = language;
  await ref.read(languagePreferenceProvider).save(language);
}
