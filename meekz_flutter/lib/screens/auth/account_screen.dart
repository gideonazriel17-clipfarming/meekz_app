import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/adult_user_profile.dart';
import '../../models/app_enums.dart';
import '../../services/app_providers.dart';
import '../../services/app_router.dart';
import '../../services/friendly_error.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/app_strings.dart';
import '../../widgets/app_language_scope.dart';
import '../../services/language_preference.dart';

/// The adult's account: details, password, consent, privacy, sign out and
/// deleting the account with all data.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider);
    final profileAsync =
        uid == null ? null : ref.watch(userProfileProvider(uid));
    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        title: Text(context.tr(AppText.accountTitle)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: context.tr(AppText.back),
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(MeekzRoutes.dashboard),
        ),
      ),
      body: profileAsync == null
          ? const LoadingBody()
          : profileAsync.when(
              loading: () => const LoadingBody(),
              error: (e, _) => ErrorBody(
                message: friendlyErrorMessage(e, context.language),
                onRetry: () => ref.invalidate(userProfileProvider(uid!)),
              ),
              data: (profile) => _AccountBody(profile: profile),
            ),
    );
  }
}

class _AccountBody extends ConsumerStatefulWidget {
  const _AccountBody({required this.profile});
  final AdultUserProfile profile;

  @override
  ConsumerState<_AccountBody> createState() => _AccountBodyState();
}

class _AccountBodyState extends ConsumerState<_AccountBody> {
  late final TextEditingController _name =
      TextEditingController(text: widget.profile.name);
  late AdultRole _role = widget.profile.role;
  bool _busy = false;

  AdultUserProfile get profile => widget.profile;
  String get uid => profile.userId;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _say(String text, {bool problem = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: problem ? MeekzColors.danger : MeekzColors.primary,
    ));
  }

  /// Runs [action] once at a time and shows any problem calmly.
  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await action();
      return true;
    } catch (e) {
      if (mounted) _say(friendlyErrorMessage(e, context.language), problem: true);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _refresh() => ref.invalidate(userProfileProvider(uid));

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _say(context.tr(AppText.nameNeeded), problem: true);
      return;
    }
    final saved = await _run(() => ref
        .read(userServiceProvider)
        .updateUserProfile(userId: uid, name: name, role: _role));
    if (saved && mounted) {
      _refresh();
      _say(context.tr(AppText.accountSaved));
    }
  }

  Future<void> _sendReset() async {
    final sent = await _run(
        () => ref.read(authServiceProvider).sendPasswordReset(profile.email));
    if (sent && mounted) _say(context.tr(AppText.accountResetSent, {'email': profile.email}));
  }

  Future<void> _withdraw() async {
    final choice = await showDialog<_Withdraw>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr(AppText.accountWithdrawTitle)),
        content: Text(context.tr(AppText.accountWithdrawMessage)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr(AppText.cancel)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _Withdraw.only),
            child: Text(context.tr(AppText.accountWithdrawOnly)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _Withdraw.andDelete),
            child: Text(context.tr(AppText.accountWithdrawAndDelete),
                style: TextStyle(color: MeekzColors.danger)),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    final deleteAll = choice == _Withdraw.andDelete;
    if (deleteAll && !await _confirmDeleteAll()) return;
    final done = await _run(() => ref
        .read(accountServiceProvider)
        .withdrawConsent(userId: uid, deleteAllData: deleteAll));
    // Partly done is still worth showing (consent is withdrawn first).
    _refresh();
    ref.invalidate(childrenProvider(uid));
    ref.invalidate(deletedChildrenProvider(uid));
    if (done && mounted) {
      _say(deleteAll ? context.tr(AppText.accountAllDeleted) : context.tr(AppText.accountWithdrawnSaved));
    }
  }

  Future<bool> _confirmDeleteAll() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr(AppText.accountDeleteAllTitle)),
        content: Text(context.tr(AppText.accountDeleteAllMessage)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr(AppText.cancel)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr(AppText.accountDeleteAllConfirm),
                style: TextStyle(color: MeekzColors.danger)),
          ),
        ],
      ),
    );
    return sure == true;
  }

  Future<void> _giveConsent() async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => const _GiveConsentDialog(),
    );
    if (agreed != true || !mounted) return;
    final done = await _run(
        () => ref.read(accountServiceProvider).giveConsent(userId: uid));
    if (done && mounted) {
      _refresh();
      _say(context.tr(AppText.accountConsentSaved));
    }
  }

  Future<void> _signOut() async {
    await _run(() => ref.read(authServiceProvider).logout());
  }

  Future<void> _deleteAccount() async {
    final messenger = ScaffoldMessenger.of(context);
    final deletedText = context.tr(AppText.accountAccountDeleted);
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DeleteAccountDialog(uid: uid),
    );
    if (deleted == true) {
      // Firebase signs the adult out; the app returns to the start.
      messenger.showSnackBar(SnackBar(
        content: Text(deletedText),
        backgroundColor: MeekzColors.primary,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final consentDate = profile.consentUpdatedAt;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        if (_busy) ...[
          const LinearProgressIndicator(),
          const SlowHint(saving: true),
          const SizedBox(height: 8),
        ],
        // ── Your details ─────────────────────────────────────────────
        SectionHeader(title: context.tr(AppText.accountDetails)),
        const SizedBox(height: 8),
        MeekzTextField(
          controller: _name,
          label: context.tr(AppText.yourName),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        Text(context.tr(AppText.iAmA), style: text.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final role in selectableAdultRoles)
              ChoiceChip(
                label: Text(context.tr(roleChipText(role))),
                selected: _role == role,
                onSelected: (_) => setState(() => _role = role),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(context.tr(AppText.emailAddress), style: text.labelLarge),
        Text(profile.email, style: text.bodyLarge),
        const SizedBox(height: 12),
        MeekzButton(
          label: context.tr(AppText.save),
          onPressed: _busy ? null : _save,
          icon: Icons.save_outlined,
        ),

        // ── Password ─────────────────────────────────────────────────
        const SizedBox(height: 28),
        SectionHeader(title: context.tr(AppText.password)),
        const SizedBox(height: 4),
        Text(context.tr(AppText.accountPasswordHint), style: text.bodyMedium),
        const SizedBox(height: 8),
        MeekzButton(
          label: context.tr(AppText.accountSendReset),
          onPressed: _busy ? null : _sendReset,
          variant: MeekzButtonVariant.secondary,
          icon: Icons.mail_outline_rounded,
        ),

        // ── Consent ──────────────────────────────────────────────────
        const SizedBox(height: 28),
        SectionHeader(title: context.tr(AppText.accountConsentTitle)),
        const SizedBox(height: 4),
        Text(
          profile.consentAccepted
              ? context.tr(AppText.accountConsentGiven)
              : context.tr(AppText.accountConsentWithdrawn),
          style: text.titleSmall?.copyWith(
            color: profile.consentAccepted
                ? MeekzColors.success
                : MeekzColors.warning,
          ),
        ),
        if (consentDate != null)
          Text(context.tr(AppText.accountConsentSince, {'date': formatDate(context.language, consentDate)})),
        const SizedBox(height: 8),
        Text('"${context.tr(AppText.consentStatement)}"',
            style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
        const SizedBox(height: 8),
        MeekzButton(
          label: profile.consentAccepted
              ? context.tr(AppText.accountWithdraw)
              : context.tr(AppText.accountGiveConsent),
          onPressed: _busy
              ? null
              : (profile.consentAccepted ? _withdraw : _giveConsent),
          variant: MeekzButtonVariant.secondary,
          icon: profile.consentAccepted
              ? Icons.block_rounded
              : Icons.check_circle_outline_rounded,
        ),

        // ── App language (saved on this phone) ───────────────────────
        const SizedBox(height: 28),
        SectionHeader(title: context.tr(AppText.languageTitle)),
        const SizedBox(height: 4),
        Text(context.tr(AppText.languageHint), style: text.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            // Same order as the welcome screen: English, BM, 中文.
            for (final language in const [
              LanguageCode.en,
              LanguageCode.ms,
              LanguageCode.zh,
            ])
              ChoiceChip(
                label: Text(languageName(language)),
                selected: context.language == language,
                onSelected: (_) => setInterfaceLanguage(ref, language),
              ),
          ],
        ),

        // ── Privacy, sign out ────────────────────────────────────────
        const SizedBox(height: 28),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.privacy_tip_outlined),
          title: Text(context.tr(AppText.privacyTitle)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(MeekzRoutes.privacy),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.logout_rounded),
          title: Text(context.tr(AppText.signOut)),
          onTap: _busy ? null : _signOut,
        ),

        // ── Delete account ───────────────────────────────────────────
        const SizedBox(height: 28),
        SectionHeader(title: context.tr(AppText.accountDeleteTitle)),
        const SizedBox(height: 4),
        Text(context.tr(AppText.accountDeleteHint), style: text.bodyMedium),
        const SizedBox(height: 8),
        MeekzButton(
          label: context.tr(AppText.accountDeleteAccount),
          onPressed: _busy ? null : _deleteAccount,
          variant: MeekzButtonVariant.danger,
          icon: Icons.delete_forever_rounded,
        ),
      ],
    );
  }
}

enum _Withdraw { only, andDelete }

/// Shows the statement again; consent is recorded only after ticking it.
class _GiveConsentDialog extends StatefulWidget {
  const _GiveConsentDialog();

  @override
  State<_GiveConsentDialog> createState() => _GiveConsentDialogState();
}

class _GiveConsentDialogState extends State<_GiveConsentDialog> {
  bool _ticked = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr(AppText.accountGiveConsentTitle)),
      content: CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _ticked,
        onChanged: (v) => setState(() => _ticked = v ?? false),
        title: Text(context.tr(AppText.accountAgreeBox)),
        subtitle: Text(context.tr(AppText.consentStatement)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr(AppText.cancel)),
        ),
        TextButton(
          onPressed: _ticked ? () => Navigator.pop(context, true) : null,
          child: Text(context.tr(AppText.accountGiveConsentConfirm)),
        ),
      ],
    );
  }
}

/// Asks for the password, then deletes the account and all data.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog({required this.uid});
  final String uid;

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _working = false;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _problem = context.tr(AppText.accountPasswordNeeded));
      return;
    }
    setState(() {
      _working = true;
      _problem = null;
    });
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(accountServiceProvider)
          .deleteAccount(userId: widget.uid, password: _password.text);
      navigator.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _working = false;
          _problem = friendlyErrorMessage(e, context.language);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_working,
      child: AlertDialog(
        title: Text(context.tr(AppText.accountDeleteAccountTitle)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr(AppText.accountDeleteAccountMessage)),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                enabled: !_working,
                decoration:
                    InputDecoration(labelText: context.tr(AppText.password)),
              ),
              if (_problem != null) ...[
                const SizedBox(height: 8),
                Text(_problem!,
                    style: const TextStyle(color: MeekzColors.danger)),
              ],
              if (_working) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
                const SlowHint(saving: true),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _working ? null : () => Navigator.pop(context, false),
            child: Text(context.tr(AppText.cancel)),
          ),
          TextButton(
            onPressed: _working ? null : _delete,
            child: Text(context.tr(AppText.accountDeleteAccountConfirm),
                style: TextStyle(color: MeekzColors.danger)),
          ),
        ],
      ),
    );
  }
}
