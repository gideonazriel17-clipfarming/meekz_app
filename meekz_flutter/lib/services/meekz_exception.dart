import '../models/app_enums.dart';
import 'app_strings.dart';

/// An error with a message written for the adult.
///
/// New code passes a [text] key ([MeekzException.text]) so the message can
/// be shown in the interface language. Older messages are plain English
/// ([MeekzException.new]); in Malay or Mandarin those show the general
/// "something went wrong" text instead of English.
class MeekzException implements Exception {
  const MeekzException(String message)
      : _message = message,
        text = null,
        args = const {};

  const MeekzException.text(AppText this.text, {this.args = const {}})
      : _message = null;

  final String? _message;
  final AppText? text;
  final Map<String, String> args;

  /// The English message (also used in logs and tests).
  String get message => _message ?? appText(LanguageCode.en, text!, args);

  /// The message in [language].
  String messageIn(LanguageCode language) {
    if (text != null) return appText(language, text!, args);
    return language == LanguageCode.en
        ? _message!
        : appText(language, AppText.errorGeneral);
  }

  @override
  String toString() => 'MeekzException: $message';
}
