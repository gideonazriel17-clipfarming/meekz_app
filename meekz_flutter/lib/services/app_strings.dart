import '../models/app_enums.dart';

part 'app_strings_en.dart';
part 'app_strings_ms.dart';
part 'app_strings_zh.dart';

/// The app's interface text in English, Bahasa Melayu and Mandarin.
///
/// A plain Dart string table (no localisation package). Every user-facing
/// string has a key here and a text in each of `app_strings_en.dart`,
/// `app_strings_ms.dart` and `app_strings_zh.dart`; a test fails if any
/// language is missing a key. Screens call `context.tr(AppText.x)` for the
/// interface language, and `appText(childLanguage, AppText.x)` in games and
/// the report, which use the child's preferred language.
///
/// Child-facing game items (prompts, answer choices) are not here; they live
/// in `lib/game_content/`.
///
/// Malay and Mandarin wording is a DRAFT: it must be checked by a native
/// speaker before use with families (see STRINGS_FOR_REVIEW.md). The
/// disclaimer texts match the server-side templates in `functions/templates/`
/// word for word.
enum AppText {
  // ── General ────────────────────────────────────────────────────────────
  back,
  cancel,
  done,
  tryAgain,
  loading,
  save,
  signOut,
  yourName,
  nameNeeded,
  iAmA,
  emailAddress,
  password,

  // ── Adult roles ────────────────────────────────────────────────────────
  roleParent,
  roleTeacher,
  roleCounsellor,
  roleSupport,
  roleCounsellorLong,
  roleSupportLong,
  roleAdmin,

  // ── Errors (friendly_error.dart) ───────────────────────────────────────
  errorOffline,
  errorNoAccess,
  errorNotFound,
  errorGeneral,
  errorPageNotFound,
  errorWrongPassword,
  errorTooManyAttempts,
  errorSignInAgain,
  errorInvalidEmail,
  errorBackHome,

  // ── Interface language ─────────────────────────────────────────────────
  languageTitle,
  languageHint,

  // ── Onboarding ─────────────────────────────────────────────────────────
  onboardingWelcomeTitle,
  onboardingWelcomeBody,
  onboardingFunTitle,
  onboardingFunBody,
  onboardingIndicatorsTitle,
  onboardingIndicatorsBody,
  onboardingNext,
  onboardingGetStarted,
  onboardingSkip,

  // ── Sign in / sign up ──────────────────────────────────────────────────
  authBackToWelcome,
  authTagline,
  authSignIn,
  authSignUp,
  authUnexpected,
  authEmailInvalid,
  authPasswordShort,
  authFullName,
  authNameRequired,
  authConsentRequired,
  authCreateAccount,
  authErrNotConfigured,
  authErrUserNotFound,
  authErrWrongPassword,
  authErrInvalidCredential,
  authErrEmailInUse,
  authErrWeakPassword,
  authErrNetwork,
  authErrFailed,

  // ── Forgot password ────────────────────────────────────────────────────
  forgotLink,
  forgotTitle,
  forgotHint,
  forgotSend,
  forgotSent,

  // ── Consent (sign-up form, consent screen, account) ────────────────────
  consentStatement,
  consentTitle,
  consentIntro,
  consentMustTick,
  consentSave,

  // ── Privacy and about ──────────────────────────────────────────────────
  privacyTitle,
  privacyWhatHeading,
  privacyWhatBody,
  privacyStoredHeading,
  privacyStoredBody,
  privacyWhereHeading,
  privacyWhereBody,
  privacyExplanationHeading,
  privacyExplanationBody,
  privacyKeptHeading,
  privacyKeptBody,
  privacyChoicesHeading,
  privacyChoicesBody,

  // ── Account screen ────────────────────────────────────────────────────────
  accountTitle,
  accountDetails,
  accountSaved,
  accountPasswordHint,
  accountSendReset,
  accountResetSent,
  accountConsentTitle,
  accountConsentGiven,
  accountConsentWithdrawn,
  accountConsentSince,
  accountWithdraw,
  accountWithdrawTitle,
  accountWithdrawMessage,
  accountWithdrawOnly,
  accountWithdrawAndDelete,
  accountWithdrawnSaved,
  accountDeleteAllTitle,
  accountDeleteAllMessage,
  accountDeleteAllConfirm,
  accountAllDeleted,
  accountGiveConsent,
  accountGiveConsentTitle,
  accountAgreeBox,
  accountGiveConsentConfirm,
  accountConsentSaved,
  accountDeleteTitle,
  accountDeleteHint,
  accountDeleteAccount,
  accountDeleteAccountTitle,
  accountDeleteAccountMessage,
  accountPasswordNeeded,
  accountDeleteAccountConfirm,
  accountAccountDeleted,
}

/// Each language's name in its own language (not translated, so an adult
/// can always find their own language).
String languageName(LanguageCode language) => switch (language) {
      LanguageCode.en => 'English',
      LanguageCode.ms => 'Bahasa Melayu',
      LanguageCode.zh => '中文',
    };

/// The roles an adult can pick (admin is set only by the developer).
const selectableAdultRoles = [
  AdultRole.parent,
  AdultRole.teacher,
  AdultRole.schoolCounselor,
  AdultRole.supportPersonnel,
];

/// Short role name for the role chips (sign-up, consent, account).
AppText roleChipText(AdultRole role) => switch (role) {
      AdultRole.parent => AppText.roleParent,
      AdultRole.teacher => AppText.roleTeacher,
      AdultRole.schoolCounselor => AppText.roleCounsellor,
      AdultRole.supportPersonnel => AppText.roleSupport,
      AdultRole.admin => AppText.roleAdmin,
    };

/// Full role name (dashboard greeting).
AppText roleFullText(AdultRole role) => switch (role) {
      AdultRole.parent => AppText.roleParent,
      AdultRole.teacher => AppText.roleTeacher,
      AdultRole.schoolCounselor => AppText.roleCounsellorLong,
      AdultRole.supportPersonnel => AppText.roleSupportLong,
      AdultRole.admin => AppText.roleAdmin,
    };

/// Review status of the interface wording, like the game content.
bool appTextIsDraft(LanguageCode language) => language != LanguageCode.en;

/// The interface text for [key] in [language]. Placeholders such as `{n}`
/// are replaced from [args] (`{'n': '2'}`).
String appText(
  LanguageCode language,
  AppText key, [
  Map<String, String> args = const {},
]) {
  var text = _texts[language]![key]!;
  args.forEach((name, value) => text = text.replaceAll('{$name}', value));
  return text;
}

/// Every key's text in [language], for the missing-key test and the review
/// list. A language that lacks a key simply does not contain it here.
Map<AppText, String> appTextTable(LanguageCode language) =>
    Map.unmodifiable(_texts[language]!);

/// The required screening disclaimer in [language]. Always shown on results.
String requiredDisclaimerText(LanguageCode language) => _disclaimers[language]!;

const Map<LanguageCode, String> _disclaimers = {
  LanguageCode.en:
      'This result is a preliminary screening indicator only. It is not a diagnosis and should not replace professional assessment by qualified medical, psychological, or educational professionals.',
  // DRAFT: same wording as functions/templates/ms.js; native check pending.
  LanguageCode.ms:
      'Keputusan ini hanyalah petunjuk saringan awal. Ia bukan diagnosis dan tidak boleh menggantikan penilaian profesional oleh pakar perubatan, psikologi, atau pendidikan yang berkelayakan.',
  // DRAFT: same wording as functions/templates/zh.js; native check pending.
  LanguageCode.zh: '此结果仅为初步筛查指标，并非诊断，不能取代合格医疗、心理或教育专业人员的专业评估。',
};

const Map<LanguageCode, Map<AppText, String>> _texts = {
  LanguageCode.en: _en,
  LanguageCode.ms: _ms,
  LanguageCode.zh: _zh,
};
