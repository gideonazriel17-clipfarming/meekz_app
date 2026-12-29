part of 'app_strings.dart';

// Mandarin (Simplified Chinese). DRAFT: every text here needs a native
// Mandarin speaker's check before use with families (listed in
// STRINGS_FOR_REVIEW.md). Locked terms: 较低 / 中等 / 较高 / 尚不明确;
// 读写相关, 数学相关, 注意力相关的任务行为; 可靠 / 需要复核 / 不完整;
// 转介指导提示.
const Map<AppText, String> _zh = {
  // ── General ────────────────────────────────────────────────────────────
  AppText.back: '返回',
  AppText.cancel: '取消',
  AppText.done: '完成',
  AppText.tryAgain: '重试',
  AppText.loading: '加载中…',
  AppText.save: '保存更改',
  AppText.signOut: '退出登录',
  AppText.yourName: '您的姓名',
  AppText.nameNeeded: '请输入您的姓名。',
  AppText.iAmA: '我的身份是',
  AppText.emailAddress: '电子邮件地址',
  AppText.password: '密码',

  // ── Adult roles ────────────────────────────────────────────────────────
  AppText.roleParent: '家长',
  AppText.roleTeacher: '教师',
  AppText.roleCounsellor: '辅导员',
  AppText.roleSupport: '支援人员',
  AppText.roleCounsellorLong: '学校辅导员',
  AppText.roleSupportLong: '支援人员',
  AppText.roleAdmin: '管理员',

  // ── Errors ─────────────────────────────────────────────────────────────
  AppText.errorOffline: '似乎没有网络连接。请检查网络后再试。',
  AppText.errorNoAccess: '无法用您的账户打开此内容。请重新登录。',
  AppText.errorNotFound: '找不到此项目，它可能已被删除。',
  AppText.errorGeneral: '出了点问题，请再试一次。',
  AppText.errorPageNotFound: '找不到此页面。',
  AppText.errorWrongPassword: '密码不正确，请再试一次。',
  AppText.errorTooManyAttempts: '尝试次数过多。请等几分钟后再试。',
  AppText.errorSignInAgain: '为了您的安全，请先退出登录，再重新登录，然后再试一次。',
  AppText.errorInvalidEmail: '请输入有效的电子邮件地址。',
  AppText.errorBackHome: '返回主页',

  // ── Interface language ─────────────────────────────────────────────────
  AppText.languageTitle: '应用语言',
  AppText.languageHint: '应用菜单和信息所用的语言。游戏和报告使用每个孩子的首选语言。',

  // ── Onboarding ─────────────────────────────────────────────────────────
  AppText.onboardingWelcomeTitle: '欢迎使用 Meekz',
  AppText.onboardingWelcomeBody: '一款趣味化筛查工具，帮助发现6至8岁儿童的早期学习相关指标。',
  AppText.onboardingFunTitle: '孩子觉得好玩，\n您获得洞察',
  AppText.onboardingFunBody: '简短有趣的游戏，涵盖读写相关、数学相关和注意力相关的任务行为，几分钟即可完成。',
  AppText.onboardingIndicatorsTitle: '初步学习指标',
  AppText.onboardingIndicatorsBody: 'Meekz 提供初步指标，引导您与教师及合格专业人员展开讨论。',
  AppText.onboardingNext: '下一步',
  AppText.onboardingGetStarted: '开始使用',
  AppText.onboardingSkip: '跳过',

  // ── Sign in / sign up ──────────────────────────────────────────────────
  AppText.authBackToWelcome: '返回欢迎页',
  AppText.authTagline: '学习指标筛查 · 6–8 岁',
  AppText.authSignIn: '登录',
  AppText.authSignUp: '注册',
  AppText.authUnexpected: '发生意外错误，请再试一次。',
  AppText.authEmailInvalid: '请输入有效的电子邮件',
  AppText.authPasswordShort: '至少 6 个字符',
  AppText.authFullName: '全名',
  AppText.authNameRequired: '请输入姓名',
  AppText.authConsentRequired: '您必须接受同意声明才能继续。',
  AppText.authCreateAccount: '创建账户',
  AppText.authErrNotConfigured:
      '此项目尚未设置 Firebase Authentication。请在 Firebase Console 中启用电子邮件/密码登录。',
  AppText.authErrUserNotFound: '找不到使用此电子邮件的账户。',
  AppText.authErrWrongPassword: '密码错误，请再试一次。',
  AppText.authErrInvalidCredential: '电子邮件或密码错误。',
  AppText.authErrEmailInUse: '使用此电子邮件的账户已存在。',
  AppText.authErrWeakPassword: '密码太弱，请至少使用 6 个字符。',
  AppText.authErrNetwork: '没有网络连接，请检查您的网络。',
  AppText.authErrFailed: '验证失败，请再试一次。',

  // ── Forgot password ────────────────────────────────────────────────────
  AppText.forgotLink: '忘记密码？',
  AppText.forgotTitle: '重设密码',
  AppText.forgotHint: '请输入您注册时使用的电子邮件地址。我们会发送一个链接，让您设置新密码。',
  AppText.forgotSend: '发送链接',
  AppText.forgotSent: '如果 {email} 有对应的账户，重设密码的链接已经发送。请查看收件箱和垃圾邮件文件夹。',

  // ── Consent ────────────────────────────────────────────────────────────
  AppText.consentStatement: '我明白 Meekz 只提供初步筛查指标，并同意为此目的安全地存储数据。',
  AppText.consentTitle: '完成设置',
  AppText.consentIntro: '使用 Meekz 之前，请填写您的资料并阅读同意声明。',
  AppText.consentMustTick: '请勾选同意声明以继续。',
  AppText.consentSave: '保存并继续',

  // ── Privacy and about ──────────────────────────────────────────────────
  AppText.privacyTitle: '隐私与关于 Meekz',
  AppText.privacyWhatHeading: 'Meekz 是什么',
  AppText.privacyWhatBody:
      'Meekz 是为大学毕业设计项目开发的筛查原型，适用于 6 至 8 岁的儿童。简短的游戏式活动会给出读写相关、数学相关和注意力相关的任务行为的初步指标。每项指标为较低、中等、较高或尚不明确。这些指标来自应用内的固定规则，而不是 AI。中等或较高的指标是提示由合格专业人员作进一步观察。',
  AppText.privacyStoredHeading: '存储哪些资料',
  AppText.privacyStoredBody:
      '您的姓名、电子邮件地址、身份和同意选择。每个孩子：您输入的姓名或昵称、年龄、首选语言，以及（如您填写）性别和年级。每次筛查：活动中的答案和反应时间、据此得出的指标，以及文字说明。',
  AppText.privacyWhereHeading: '存储在哪里',
  AppText.privacyWhereBody:
      '存储在 Google Firebase（Cloud Firestore）中，并与您的账户关联。在应用内，只有您可以查看或更改这些资料。项目开发者可以访问数据库以进行维护。',
  AppText.privacyExplanationHeading: '文字说明',
  AppText.privacyExplanationBody:
      '为了给每个领域写出浅白的说明，Meekz 只会通过 Meekz 自己的服务器，把指标等级、可靠性等级、活动中的计数（例如答对、跳过或作答较慢的题数，以及点击了多少颗星星）和报告语言发送给 AI 服务。孩子的姓名、年龄和学校以及您的资料从不发送。AI 只负责说明结果，并不决定结果。如果 AI 暂时无法使用，报告会显示"暂时无法提供说明"，您可以重试；指标和转介指导提示始终会显示。',
  AppText.privacyKeptHeading: '保留多久',
  AppText.privacyKeptBody: '保留至您删除为止。移到回收站的孩子资料会在 {days} 天后被永久删除；Meekz 会在您下次打开回收站时执行。',
  AppText.privacyChoicesHeading: '您的选择',
  AppText.privacyChoicesBody:
      '您可以编辑孩子资料、将其移到回收站，或连同所有结果永久删除。在"账户"页面，您可以撤回同意（之后新的筛查会暂停）、删除所有数据，或连同所有数据删除您的账户。',

  // ── Account screen ────────────────────────────────────────────────────────
  AppText.accountTitle: '账户',
  AppText.accountDetails: '您的资料',
  AppText.accountSaved: '您的资料已保存。',
  AppText.accountPasswordHint: '我们会通过电子邮件发送一个链接，让您设置新密码。',
  AppText.accountSendReset: '发送重设密码邮件',
  AppText.accountResetSent: '重设密码的链接已发送到 {email}。请查看收件箱和垃圾邮件文件夹。',
  AppText.accountConsentTitle: '同意',
  AppText.accountConsentGiven: '已同意',
  AppText.accountConsentWithdrawn: '已撤回同意：新的筛查已暂停',
  AppText.accountConsentSince: '最后更改于 {date}。',
  AppText.accountWithdraw: '撤回同意',
  AppText.accountWithdrawTitle: '要撤回同意吗？',
  AppText.accountWithdrawMessage: '在您再次同意之前，新的筛查将被暂停。已保存的结果会保留在 Meekz 中，直到您删除为止。您也可以现在删除所有数据。',
  AppText.accountWithdrawOnly: '仅撤回',
  AppText.accountWithdrawAndDelete: '撤回并删除所有数据',
  AppText.accountWithdrawnSaved: '已撤回同意。新的筛查已暂停。',
  AppText.accountDeleteAllTitle: '要现在删除所有数据吗？',
  AppText.accountDeleteAllMessage: '这会删除所有孩子资料（包括回收站中的资料），以及他们的所有筛查、游戏结果和报告。您的账户会保留，之后仍可登录。此操作无法撤销。',
  AppText.accountDeleteAllConfirm: '删除所有数据',
  AppText.accountAllDeleted: '已撤回同意，所有孩子资料已被永久删除。',
  AppText.accountGiveConsent: '重新同意',
  AppText.accountGiveConsentTitle: '同意',
  AppText.accountAgreeBox: '我已阅读并同意此声明。',
  AppText.accountGiveConsentConfirm: '同意',
  AppText.accountConsentSaved: '谢谢。已记录您的同意。',
  AppText.accountDeleteTitle: '删除账户',
  AppText.accountDeleteHint: '删除您的账户、所有孩子资料（包括回收站）以及所有筛查和报告。此操作无法撤销。',
  AppText.accountDeleteAccount: '删除账户和所有数据',
  AppText.accountDeleteAccountTitle: '要删除您的账户吗？',
  AppText.accountDeleteAccountMessage: '您在 Meekz 中保存的所有内容都会被永久删除：您的账户、所有孩子资料，以及所有筛查和报告。请输入密码以确认。',
  AppText.accountPasswordNeeded: '请输入您的密码。',
  AppText.accountDeleteAccountConfirm: '全部删除',
  AppText.accountAccountDeleted: '您的账户和所有数据已被永久删除。',
};
