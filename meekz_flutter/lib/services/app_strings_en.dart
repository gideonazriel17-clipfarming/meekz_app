part of 'app_strings.dart';

// English: the reviewed source wording (British spelling).
const Map<AppText, String> _en = {
  // ── General ────────────────────────────────────────────────────────────
  AppText.back: 'Back',
  AppText.cancel: 'Cancel',
  AppText.done: 'Done',
  AppText.tryAgain: 'Try again',
  AppText.loading: 'Loading…',
  AppText.save: 'Save changes',
  AppText.signOut: 'Sign out',
  AppText.yourName: 'Your name',
  AppText.nameNeeded: 'Please enter your name.',
  AppText.iAmA: 'I am a',
  AppText.emailAddress: 'Email address',
  AppText.password: 'Password',

  // ── Adult roles ────────────────────────────────────────────────────────
  AppText.roleParent: 'Parent',
  AppText.roleTeacher: 'Teacher',
  AppText.roleCounsellor: 'Counsellor',
  AppText.roleSupport: 'Support',
  AppText.roleCounsellorLong: 'School Counsellor',
  AppText.roleSupportLong: 'Support Personnel',
  AppText.roleAdmin: 'Admin',

  // ── Errors ─────────────────────────────────────────────────────────────
  AppText.errorOffline: 'There seems to be no internet connection. Please '
      'check the connection and try again.',
  AppText.errorNoAccess:
      'This could not be opened with your account. Please sign in again.',
  AppText.errorNotFound:
      'This item could not be found. It may have been deleted.',
  AppText.errorGeneral: 'Something went wrong. Please try again.',
  AppText.errorPageNotFound: 'This page could not be found.',
  AppText.errorWrongPassword: 'That password is not correct. Please try again.',
  AppText.errorTooManyAttempts: 'There have been too many attempts. Please '
      'wait a few minutes and try again.',
  AppText.errorSignInAgain: 'For your safety, please sign out, sign in '
      'again, and then try once more.',
  AppText.errorInvalidEmail: 'Please enter a valid email address.',
  AppText.errorBackHome: 'Back to home',

  // ── Interface language ─────────────────────────────────────────────────
  AppText.languageTitle: 'App language',
  AppText.languageHint: 'The language of the app\'s menus and messages. '
      'Games and reports use each child\'s preferred language.',

  // ── Onboarding ─────────────────────────────────────────────────────────
  AppText.onboardingWelcomeTitle: 'Welcome to Meekz',
  AppText.onboardingWelcomeBody: 'A gentle, gamified screening tool that '
      'helps spot early learning-related indicators in children aged 6 to 8.',
  AppText.onboardingFunTitle: 'Fun for children,\nInsightful for you',
  // Locked terms (29 Dec 2026): was "across literacy, numeracy, and attention".
  AppText.onboardingFunBody: 'Short, engaging games covering '
      'literacy-related, numeracy-related and attention-related task '
      'behaviour, completed in minutes, not hours.',
  AppText.onboardingIndicatorsTitle: 'Preliminary learning indicators',
  AppText.onboardingIndicatorsBody: 'Meekz provides preliminary indicators '
      'to guide conversations with teachers and qualified professionals.',
  AppText.onboardingNext: 'Next',
  AppText.onboardingGetStarted: 'Get Started',
  AppText.onboardingSkip: 'Skip',

  // ── Sign in / sign up ──────────────────────────────────────────────────
  AppText.authBackToWelcome: 'Back to Welcome',
  AppText.authTagline: 'Learning indicator screening · Ages 6–8',
  AppText.authSignIn: 'Sign In',
  AppText.authSignUp: 'Sign Up',
  AppText.authUnexpected: 'An unexpected error occurred. Please try again.',
  AppText.authEmailInvalid: 'Enter a valid email',
  AppText.authPasswordShort: 'Minimum 6 characters',
  AppText.authFullName: 'Full name',
  AppText.authNameRequired: 'Name is required',
  AppText.authConsentRequired:
      'You must accept the consent statement to continue.',
  AppText.authCreateAccount: 'Create Account',
  AppText.authErrNotConfigured: 'Firebase Authentication is not configured '
      'for this project. Enable Email/Password sign-in in Firebase Console.',
  AppText.authErrUserNotFound: 'No account found with this email.',
  AppText.authErrWrongPassword: 'Incorrect password. Please try again.',
  AppText.authErrInvalidCredential: 'Incorrect email or password.',
  AppText.authErrEmailInUse: 'An account with this email already exists.',
  AppText.authErrWeakPassword:
      'Password is too weak. Use at least 6 characters.',
  AppText.authErrNetwork: 'No internet connection. Please check your network.',
  AppText.authErrFailed: 'Authentication failed. Please try again.',

  // ── Forgot password ────────────────────────────────────────────────────
  AppText.forgotLink: 'Forgot password?',
  AppText.forgotTitle: 'Reset your password',
  AppText.forgotHint: 'Enter the email address you signed up with. We will '
      'email you a link to choose a new password.',
  AppText.forgotSend: 'Send link',
  // Firebase does not reveal whether an account exists, so neither do we.
  AppText.forgotSent: 'If an account exists for {email}, a link to reset '
      'the password has been sent. Please check the inbox and the spam '
      'folder.',

  // ── Consent ────────────────────────────────────────────────────────────
  AppText.consentStatement: 'I understand that Meekz provides preliminary '
      'screening indicators only, and I consent to data being stored '
      'securely for this purpose.',
  AppText.consentTitle: 'Finish setting up',
  AppText.consentIntro: 'Before using Meekz, please add your details and '
      'read the consent statement.',
  AppText.consentMustTick: 'Please tick the consent statement to continue.',
  AppText.consentSave: 'Save and continue',

  // ── Privacy and about ──────────────────────────────────────────────────
  AppText.privacyTitle: 'Privacy and about Meekz',
  AppText.privacyWhatHeading: 'What Meekz is',
  AppText.privacyWhatBody: 'Meekz is a screening prototype for children aged '
      '6 to 8, built for a university final-year project. Short game-like '
      'activities give preliminary indicators for literacy, numeracy and '
      'attention-related task behaviour. Each indicator is low, moderate, '
      'high or inconclusive. They come from fixed rules in the app, not from '
      'AI. A moderate or high indicator is a prompt for further observation '
      'by a qualified professional.',
  AppText.privacyStoredHeading: 'What is stored',
  AppText.privacyStoredBody: 'Your name, email address, role and consent '
      'choice. For each child: the name or nickname you enter, age, '
      'preferred language, and gender and school year if you add them. For '
      'each screening: the answers and response times from the activities, '
      'the indicators worked out from them, and the written explanation.',
  AppText.privacyWhereHeading: 'Where it is stored',
  AppText.privacyWhereBody: 'In Google Firebase (Cloud Firestore), linked to '
      'your account. In the app, only you can see or change it. The project '
      'developer can access the database to maintain it.',
  AppText.privacyExplanationHeading: 'The written explanation',
  AppText.privacyExplanationBody: 'To write a plain-language explanation for '
      'each area, Meekz sends only the indicator levels, the reliability '
      'level, counts from the activities (for example how many answers were '
      'correct, skipped or slow, and how many stars were tapped) and the '
      'report language, through Meekz\'s own server, to an AI service. The '
      'child\'s name, age and school and your details are never sent. The AI '
      'only explains the result; it does not decide it. If the AI is not '
      'available, the report shows "Explanation unavailable" and you can try '
      'again; the indicators and referral guidance prompts are always shown.',
  AppText.privacyKeptHeading: 'How long it is kept',
  AppText.privacyKeptBody: 'Until you delete it. A child profile moved to the '
      'Recycle Bin is deleted permanently {days} days later; Meekz does this '
      'the next time you open the Recycle Bin.',
  AppText.privacyChoicesHeading: 'Your choices',
  AppText.privacyChoicesBody: 'You can edit a child profile, move it to the '
      'Recycle Bin, or delete it permanently with all its results. On the '
      'Account screen you can withdraw consent (new screenings are then '
      'paused), delete all data, or delete your account with all data.',

  // ── Account screen ────────────────────────────────────────────────────────
  AppText.accountTitle: 'Account',
  AppText.accountDetails: 'Your details',
  AppText.accountSaved: 'Your details were saved.',
  AppText.accountPasswordHint: 'We will email you a link to choose a new password.',
  AppText.accountSendReset: 'Send password reset email',
  AppText.accountResetSent: 'A link to reset your password was sent to {email}. Please check the inbox and the spam folder.',
  AppText.accountConsentTitle: 'Consent',
  AppText.accountConsentGiven: 'Consent given',
  AppText.accountConsentWithdrawn: 'Consent withdrawn: new screenings are paused',
  AppText.accountConsentSince: 'Last changed on {date}.',
  AppText.accountWithdraw: 'Withdraw consent',
  AppText.accountWithdrawTitle: 'Withdraw consent?',
  AppText.accountWithdrawMessage: 'New screenings will be blocked until you give consent again. Results already saved stay in Meekz until you delete them. You can also delete all your data now.',
  AppText.accountWithdrawOnly: 'Withdraw only',
  AppText.accountWithdrawAndDelete: 'Withdraw and delete all data',
  AppText.accountWithdrawnSaved: 'Consent withdrawn. New screenings are paused.',
  AppText.accountDeleteAllTitle: 'Delete all data now?',
  AppText.accountDeleteAllMessage: 'This deletes every child profile, including those in the Recycle Bin, and all of their screenings, game results and reports. Your account stays, so you can sign in again later. This cannot be undone.',
  AppText.accountDeleteAllConfirm: 'Delete all data',
  AppText.accountAllDeleted: 'Consent withdrawn and all child data deleted permanently.',
  AppText.accountGiveConsent: 'Give consent again',
  AppText.accountGiveConsentTitle: 'Give consent',
  AppText.accountAgreeBox: 'I have read and agree to this statement.',
  AppText.accountGiveConsentConfirm: 'Give consent',
  AppText.accountConsentSaved: 'Thank you. Consent was recorded.',
  AppText.accountDeleteTitle: 'Delete account',
  AppText.accountDeleteHint: 'Deletes your account, every child profile (including the Recycle Bin) and all screenings and reports. This cannot be undone.',
  AppText.accountDeleteAccount: 'Delete account and all data',
  AppText.accountDeleteAccountTitle: 'Delete your account?',
  AppText.accountDeleteAccountMessage: 'Everything you saved in Meekz will be deleted permanently: your account, all child profiles, and all screenings and reports. To confirm, please enter your password.',
  AppText.accountPasswordNeeded: 'Please enter your password.',
  AppText.accountDeleteAccountConfirm: 'Delete everything',
  AppText.accountAccountDeleted: 'Your account and all data were deleted permanently.',
};
