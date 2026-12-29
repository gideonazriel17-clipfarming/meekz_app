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

  // ── Shared labels (indicators, reliability, history, dates) ───────────────
  AppText.overallIndicator: 'Overall indicator',
  AppText.literacyIndicator: 'Literacy-related indicator',
  AppText.numeracyIndicator: 'Numeracy-related indicator',
  AppText.attentionIndicator: 'Attention-related task-behaviour indicator',
  AppText.levelLow: 'low',
  AppText.levelModerate: 'moderate',
  AppText.levelHigh: 'high',
  AppText.levelInconclusive: 'inconclusive',
  AppText.reliabilityValid: 'Reliable',
  AppText.reliabilityCaution: 'Review needed',
  AppText.reliabilityInvalid: 'Incomplete',
  AppText.reliabilityInvalidBody: 'Not all domains were completed. This result should be repeated before interpretation.',
  AppText.reliabilityCautionBody: 'Some task patterns may have affected reliability. Consider repeating the activities.',
  AppText.domainLiteracy: 'Literacy-related',
  AppText.domainNumeracy: 'Numeracy-related',
  AppText.domainAttention: 'Attention-related task behaviour',
  AppText.historyCompleted: 'Completed',
  AppText.historyEndedEarly: 'Ended early',
  AppText.historyUnfinished: 'Not finished',
  AppText.historyDiscarded: 'Discarded',
  AppText.dateNotRecorded: 'Date not recorded',
  AppText.referralGuidanceTitle: 'Referral guidance prompts',
  AppText.childAge: 'Age {age}',
  AppText.addChild: 'Add Child',

  // ── Home screen and Recycle Bin ───────────────────────────────────────────
  AppText.dashboardChildrenHint: 'Tap a child to see their screenings, or "Start Screening" to begin.',
  AppText.dashboardChildren: 'Children',
  AppText.dashboardRecycleBin: 'Recycle Bin',
  AppText.dashboardLoadingProfiles: 'Loading profiles…',
  AppText.dashboardHello: 'Hello, {name} 👋',
  AppText.dashboardStartScreening: 'Start Screening',
  AppText.dashboardNoChildren: 'No children added yet',
  AppText.dashboardNoChildrenHint: 'Tap "Add Child" to create a profile\nand begin a screening session.',
  AppText.dashboardRestored: 'Restored {name} successfully!',
  AppText.dashboardBinEmpty: 'Recycle Bin is empty',
  AppText.dashboardRestore: 'Restore',

  // ── Child screen ──────────────────────────────────────────────────────────
  AppText.childEdit: 'Edit profile',
  AppText.childAgeAndLanguage: 'Age {age}  ·  {language}',
  AppText.childLastScreened: 'Last screened: {date}.',
  AppText.childNotScreened: 'Not screened yet.',
  AppText.childStartNew: 'Start a new screening',
  AppText.childCompare: 'Compare two screenings',
  AppText.childHistory: 'Screening history',
  AppText.childNoHistory: 'No screenings yet.',
  AppText.childActivities: '{done} of 3 activities',

  // ── Compare screenings ────────────────────────────────────────────────────
  AppText.compareTitle: 'Compare screenings',
  AppText.compareIntro: 'Choose two finished screenings to see how each indicator compares.',
  AppText.compareFrom: 'Earlier screening',
  AppText.compareTo: 'Later screening',
  AppText.compareEndedEarlyNote: '(ended early)',
  AppText.compareNeedTwo: 'Two finished screenings are needed before they can be compared.',
  AppText.compareChooseDifferent: 'Choose two different screenings.',
  AppText.compareFromTo: 'From {a} to {b}',
  AppText.compareCaution: 'A change between two screenings can have many causes, such as how the child felt on the day. Indicators are preliminary and are best read together with what you see day to day.',
  AppText.compareGuidanceFrom: 'Based on the latest completed screening only ({date}).',
  AppText.compareOpenLatestReport: 'Open the latest report to see its referral guidance prompts.',
  AppText.compareStayed: '{measure}: stayed {level}.',
  AppText.compareChanged: '{measure}: changed from {from} to {to}.',
  AppText.compareReliability: 'Reliability on {date}: {status}.',

  // ── Deleting a child profile ──────────────────────────────────────────────
  AppText.deletionMoreOptions: 'More options',
  AppText.deletionMoveToBin: 'Move to Recycle Bin',
  AppText.deletionBinTitle: 'Move to Recycle Bin?',
  AppText.deletionDeleteForever: 'Delete permanently',
  AppText.deletionForeverTitle: 'Delete {name} permanently?',
  AppText.deletionForeverMessage: 'This deletes {name}\'s profile and all of their screenings, game results and reports from Meekz. This cannot be undone.',
  AppText.deletionDeleting: 'Deleting…',
  AppText.deletionDeleted: '{name} was deleted permanently.',
  AppText.deletionUnfinished: 'The deletion is not finished yet. It will finish when you open the Recycle Bin, or you can try again there.',
  AppText.deletionGoesOn: 'Deleted permanently after {date}',
  AppText.deletionPending: 'Deletion not finished',
  AppText.deletionFinishDeleting: 'Finish deleting',
  AppText.deletionBinMessage: '{name} will be moved to the Recycle Bin with all screening results. You can restore it from the Recycle Bin on the home screen within {days} days; after that it is deleted permanently.',
  AppText.deletionThisProfile: 'This profile',
  AppText.deletionBinExplainer: 'Profiles here are hidden from the home screen and keep their results. Each one is deleted permanently {days} days after it was moved here. Meekz does this when you open the Recycle Bin.',

  // ── Deletion errors ───────────────────────────────────────────────────────
  AppText.deletionChildNotFound: 'This child profile could not be found. It may already have been deleted.',
  AppText.deletionCannotRestore: 'This profile is being deleted permanently and cannot be restored.',

  // ── Starting a screening ──────────────────────────────────────────────────
  AppText.startStarting: 'Starting the screening…',
  AppText.startTitle: 'Before you start',
  AppText.startIntro: 'Please confirm the following before {name} begins this screening:',
  AppText.startConfirm: 'I confirm, start',
  AppText.startOpenTitle: 'Unfinished screening',
  AppText.startDiscardNote: 'If you discard it, the activities already played in it will not be used in any report.',
  AppText.startResume: 'Resume',
  AppText.startDiscardAndNew: 'Discard and start new',
  AppText.startPoint1: 'I am {name}\'s parent or guardian, or I have their permission for this screening.',
  AppText.startPoint2: '{name} is ready to play now, and I will stay nearby.',
  AppText.startPoint3: 'I understand that Meekz gives preliminary screening indicators only, not a professional assessment.',
  AppText.startOpenMessageOn: '{name} has a screening that was started on {date} and is not finished ({done} of 3 activities done).',
  AppText.startOpenMessage: '{name} has a screening that was started and is not finished ({done} of 3 activities done).',

  // ── Consent withdrawn ─────────────────────────────────────────────────────
  AppText.consentGateTitle: 'Consent needed',
  AppText.consentGateMessage: 'You have withdrawn consent, so new screenings cannot be started or continued. Your saved results are still here. To screen again, give consent on the Account screen.',
  AppText.consentGateClose: 'Close',
  AppText.consentGateReview: 'Go to Account',
  AppText.consentGateNotice: 'Consent withdrawn: new screenings are paused.',
  AppText.consentGateBlocked: 'Consent has been withdrawn, so this activity cannot be played. You can give consent again on the Account screen.',

  // ── Slow connection ───────────────────────────────────────────────────────
  AppText.loadingSlow: 'This is taking longer than usual. Please check the internet connection.',
  AppText.loadingSlowSave: 'Still saving. Please check the internet connection. Meekz finishes saving by itself when the connection returns, so there is no need to start again.',

  // ── Screening progress errors ─────────────────────────────────────────────
  AppText.progressAlreadyDone: 'This activity is already done for this screening. Each activity can be played once per screening.',
  AppText.progressSessionFinished: 'This screening is already finished. Start a new screening to play again.',
  AppText.progressSessionDiscarded: 'This screening was discarded. Start a new screening to play again.',
  AppText.progressNothingToReport: 'Finish at least one activity before ending the screening early.',

  // ── Child profile form ────────────────────────────────────────────────────
  AppText.childFormAgeNeeded: 'Please select the child\'s age.',
  AppText.childFormEditTitle: 'Edit Child Profile',
  AppText.childFormLoading: 'Loading profile…',
  AppText.childFormNameTitle: 'Child\'s name or nickname',
  AppText.childFormNameLabel: 'Name / Nickname',
  AppText.childFormNameHint: 'e.g. Amir, Lily',
  AppText.childFormNameRequired: 'Name is required',
  AppText.childFormAge: 'Age',
  AppText.childFormAgeHint: 'Meekz supports children aged 6 to 8 only.',
  AppText.childFormYears: 'years',
  AppText.childFormGender: 'Gender (optional)',
  AppText.childFormBoy: '👦 Boy',
  AppText.childFormGirl: '👧 Girl',
  AppText.childFormPreferNot: 'Prefer not to say',
  AppText.childFormLanguage: 'Preferred language',
  AppText.childFormSchoolYear: 'School year (optional)',
  AppText.childFormSchoolHint: 'e.g. Year 1, Darjah 1',
  AppText.childFormSave: 'Save Changes',

  // ── Screening menu ────────────────────────────────────────────────────────
  AppText.assessmentDone: 'Done',
  AppText.assessmentSignedOut: 'Please sign in again.',
  AppText.assessmentLeaveHint: 'You can leave and come back later. Finished activities are saved.',
  AppText.assessmentDiscard: 'Discard',
  AppText.assessmentDiscardTitle: 'Discard this screening?',
  AppText.assessmentDiscardMessage: 'The activities already played in this screening will not be used in any report, and it cannot be continued. To keep it for later, go back instead.',
  AppText.assessmentKeep: 'Keep it',
  AppText.assessmentDiscardConfirm: 'Discard',
  AppText.assessmentEndEarly: 'End early and see report',
  AppText.assessmentEndEarlyTitle: 'End the screening now?',
  AppText.assessmentKeepPlaying: 'Keep playing',
  AppText.assessmentEndEarlyConfirm: 'End and see report',
  AppText.assessmentClosedFinished: 'This screening is finished.',
  AppText.assessmentClosedDiscarded: 'This screening was discarded. Start a new screening from the home screen.',
  AppText.assessmentViewReport: 'View report',
  AppText.assessmentEndEarlyMessageOne: '{done} of 3 activities is done. The report will show the activities not done as inconclusive, and this screening cannot be continued afterwards.',
  AppText.assessmentEndEarlyMessage: '{done} of 3 activities are done. The report will show the activities not done as inconclusive, and this screening cannot be continued afterwards.',
  AppText.assessmentLoading: 'Loading session…',
  AppText.assessmentTitle: 'Assessment',
  AppText.assessmentDomains: 'Screening Domains',
  AppText.assessmentDomainsHint: 'Complete all three activities to generate a full report.',
  AppText.assessmentViewFullReport: 'View Full Report',
  AppText.assessmentRemaining: '{count} domain(s) remaining',
  AppText.assessmentProgress: '{completed} of {total} domains completed',
  AppText.assessmentLiteracyHint: 'Reading patterns, phonics awareness, and letter recognition.',
  AppText.assessmentNumeracyHint: 'Number sense, counting, and basic arithmetic.',
  AppText.assessmentAttentionHint: 'Sustained focus, impulse control, and task consistency.',
  AppText.assessmentStart: 'Start',

  // ── Games (child's language) ──────────────────────────────────────────────
  AppText.gameLoadFailed: 'This activity could not be loaded. Please go back and try again.',
  AppText.gameSizeTap: '{rounds} short rounds · {practice} practice + {turns} turns',
  AppText.gameSizeGoNoGo: '{practice} practice + {pictures} pictures · about 1 minute',
  AppText.gameSaving: 'Saving results…',
  AppText.gameSaveFailed: 'The result could not be saved. Please check the internet connection and try again.',
  AppText.gameExit: 'Exit',
  AppText.gameExitTitle: 'Exit game?',
  AppText.gameExitMessage: 'Progress for this domain will not be saved.',
  AppText.gameContinue: 'Continue',
  AppText.gameStart: 'Start',
  AppText.gameNext: 'Next',
  AppText.gameSkip: 'Skip',
  AppText.gamePractice: 'Practice',
  AppText.gameReady: 'Ready to begin?',
  AppText.gameStartActivity: 'Start Activity',
  AppText.gameInstructionsLiteracy: 'Your child will play Sound Catcher: two short rounds where they hear a sound or a word and tap the matching letter or picture. Each round starts with a practice turn. Read each prompt in the speech bubble aloud exactly as written. When a word appears on a card, do not read the card: your child reads it. Do not point to or hint at the answer.',
  AppText.gameInstructionsNumeracy: 'Your child will play three short number games: tapping the side that has more, tapping a number of objects and then the tick, and finding a number. Each round starts with a practice turn. Read each prompt in the speech bubble aloud exactly as written. Do not point, count along or hint at the answer.',
  AppText.gameInstructionsAttention: 'Your child will see a star, a moon or a cloud, one at a time. They tap the star only, as quickly as they can, and do not tap the moon or the cloud. There are 3 practice pictures first. Read each instruction on the screen aloud exactly as written. Please do not help during the game.',
  AppText.gameReadAloudBubble: 'Adult: read the speech bubble aloud, exactly as written.',
  AppText.gameReadAloudText: 'Adult: read this aloud, exactly as written.',

  // ── Report (screening's language) ─────────────────────────────────────────
  AppText.reportGenerating: 'Generating report…',
  AppText.reportTitle: 'Screening Report',
  AppText.reportOverall: 'Overall',
  AppText.reportBannerLow: 'Low Indicator',
  AppText.reportBannerModerate: 'Moderate Indicator',
  AppText.reportBannerHigh: 'High Indicator',
  AppText.reportBannerInconclusive: 'Inconclusive',
  AppText.reportDomainIndicators: 'Domain Indicators',
  AppText.reportBasedOn: 'Based on completed activities',
  AppText.reportSuggestTitle: 'What the results suggest',
  AppText.reportWriting: 'Writing the explanation…',
  AppText.reportUnavailable: 'Explanation unavailable',
  AppText.reportUnavailableHint: 'The written explanation could not be prepared just now. The indicators, referral guidance prompts and disclaimer on this page are complete.',
  AppText.reportGeneratedOn: 'Generated on {date}',
  AppText.reportBackToDashboard: 'Back to Dashboard',
  AppText.reportIncompleteTitle: 'Incomplete screening',
  AppText.reportIncompleteOne: 'This screening was ended early: only {done} of 3 activities was completed. Activities not completed are shown as inconclusive, so this report gives a partial picture only.',
  AppText.reportIncomplete: 'This screening was ended early: only {done} of 3 activities were completed. Activities not completed are shown as inconclusive, so this report gives a partial picture only.',

  // ── Error messages from the services ──────────────────────────────────────
  AppText.errorSomethingWrong: 'Something went wrong',
  AppText.errorExplanationService: 'The explanation service is unavailable.',
  AppText.errorSignInFirst: 'Please sign in first.',
  AppText.errorChildNotFound: 'Child profile was not found.',
  AppText.errorChildDeletedNoUpdate: 'Deleted child profiles cannot be updated.',
  AppText.errorChildNotDeleted: 'Child profile is not deleted.',
  AppText.errorNegativeMetrics: 'Game result metrics cannot be negative.',
  AppText.errorExplanationNotSaved: 'The explanation could not be saved.',
  AppText.errorClassificationNotFound: 'Rule-based classification was not found.',
  AppText.errorConsentMissing: 'Consent must be provided before screening.',
  AppText.errorAdultConsentRequired: 'Adult consent is required before screening.',
  AppText.errorSessionNotFound: 'Screening session was not found.',
  AppText.errorAgeRange: 'Only children aged 6 to 8 can proceed with screening.',
  AppText.errorAnswerCounts: 'Correct and incorrect answers cannot exceed total questions.',
  AppText.errorNotEligible: 'This child profile is not eligible to start screening.',
  AppText.errorFinishSetup: 'Please finish setting up your account and review the consent statement.',
};
