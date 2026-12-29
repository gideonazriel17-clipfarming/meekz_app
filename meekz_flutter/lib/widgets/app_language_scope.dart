import 'package:flutter/widgets.dart';

import '../models/app_enums.dart';
import '../services/app_strings.dart';

/// Makes the interface language available to every screen and dialog.
///
/// [MeekzApp] places this above the navigator and rebuilds it when the
/// adult picks another language (onboarding or the Account screen), so
/// every widget that reads [AppTextContext.tr] redraws in the new language.
///
/// Games and the report do not use this: they use the child's preferred
/// language, passed to [appText] directly.
class AppLanguageScope extends InheritedWidget {
  const AppLanguageScope({
    super.key,
    required this.language,
    required super.child,
  });

  final LanguageCode language;

  /// The interface language; English when no scope is above [context]
  /// (for example in a test that shows a single widget).
  static LanguageCode of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppLanguageScope>()?.language ??
      LanguageCode.en;

  @override
  bool updateShouldNotify(AppLanguageScope oldWidget) =>
      language != oldWidget.language;
}

/// Short helpers so screens can write `context.tr(AppText.accountTitle)`.
extension AppTextContext on BuildContext {
  /// The interface language picked by the adult.
  LanguageCode get language => AppLanguageScope.of(this);

  /// [key] in the interface language, with `{name}` placeholders filled
  /// from [args].
  String tr(AppText key, [Map<String, String> args = const {}]) =>
      appText(language, key, args);
}
