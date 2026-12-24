import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/adult_user_profile.dart';
import '../../models/app_enums.dart';
import '../../services/app_providers.dart';
import '../../services/app_router.dart';
import '../../services/friendly_error.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import 'consent_screen.dart';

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
        title: const Text(AccountText.title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: AccountText.back,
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
                message: friendlyErrorMessage(e),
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
      if (mounted) _say(friendlyErrorMessage(e), problem: true);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _refresh() => ref.invalidate(userProfileProvider(uid));

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _say(AccountText.nameNeeded, problem: true);
      return;
    }
    final saved = await _run(() => ref
        .read(userServiceProvider)
        .updateUserProfile(userId: uid, name: name, role: _role));
    if (saved && mounted) {
      _refresh();
      _say(AccountText.saved);
    }
  }

  Future<void> _sendReset() async {
    final sent = await _run(
        () => ref.read(authServiceProvider).sendPasswordReset(profile.email));
    if (sent && mounted) _say(AccountText.resetSent(profile.email));
  }

  Future<void> _withdraw() async {
    final choice = await showDialog<_Withdraw>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AccountText.withdrawTitle),
        content: const Text(AccountText.withdrawMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(AccountText.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _Withdraw.only),
            child: const Text(AccountText.withdrawOnly),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _Withdraw.andDelete),
            child: const Text(AccountText.withdrawAndDelete,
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
      _say(deleteAll ? AccountText.allDeleted : AccountText.withdrawnSaved);
    }
  }

  Future<bool> _confirmDeleteAll() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AccountText.deleteAllTitle),
        content: const Text(AccountText.deleteAllMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AccountText.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AccountText.deleteAllConfirm,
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
      _say(AccountText.consentSaved);
    }
  }

  Future<void> _signOut() async {
    await _run(() => ref.read(authServiceProvider).logout());
  }

  Future<void> _deleteAccount() async {
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DeleteAccountDialog(uid: uid),
    );
    if (deleted == true) {
      // Firebase signs the adult out; the app returns to the start.
      messenger.showSnackBar(const SnackBar(
        content: Text(AccountText.accountDeleted),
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
        const SectionHeader(title: AccountText.details),
        const SizedBox(height: 8),
        MeekzTextField(
          controller: _name,
          label: AccountText.name,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        Text(AccountText.role, style: text.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final role in ConsentText.roles.keys)
              ChoiceChip(
                label: Text(ConsentText.roles[role]!),
                selected: _role == role,
                onSelected: (_) => setState(() => _role = role),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(AccountText.email, style: text.labelLarge),
        Text(profile.email, style: text.bodyLarge),
        const SizedBox(height: 12),
        MeekzButton(
          label: AccountText.save,
          onPressed: _busy ? null : _save,
          icon: Icons.save_outlined,
        ),

        // ── Password ─────────────────────────────────────────────────
        const SizedBox(height: 28),
        const SectionHeader(title: AccountText.passwordTitle),
        const SizedBox(height: 4),
        Text(AccountText.passwordHint, style: text.bodyMedium),
        const SizedBox(height: 8),
        MeekzButton(
          label: AccountText.sendReset,
          onPressed: _busy ? null : _sendReset,
          variant: MeekzButtonVariant.secondary,
          icon: Icons.mail_outline_rounded,
        ),

        // ── Consent ──────────────────────────────────────────────────
        const SizedBox(height: 28),
        const SectionHeader(title: AccountText.consentTitle),
        const SizedBox(height: 4),
        Text(
          profile.consentAccepted
              ? AccountText.consentGiven
              : AccountText.consentWithdrawn,
          style: text.titleSmall?.copyWith(
            color: profile.consentAccepted
                ? MeekzColors.success
                : MeekzColors.warning,
          ),
        ),
        if (consentDate != null)
          Text(AccountText.consentSince(
              DateFormat('d MMM yyyy').format(consentDate))),
        const SizedBox(height: 8),
        Text('"${ConsentText.statement}"',
            style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
        const SizedBox(height: 8),
        MeekzButton(
          label: profile.consentAccepted
              ? AccountText.withdraw
              : AccountText.giveConsent,
          onPressed: _busy
              ? null
              : (profile.consentAccepted ? _withdraw : _giveConsent),
          variant: MeekzButtonVariant.secondary,
          icon: profile.consentAccepted
              ? Icons.block_rounded
              : Icons.check_circle_outline_rounded,
        ),

        // ── Privacy, sign out ────────────────────────────────────────
        const SizedBox(height: 28),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text(AccountText.privacy),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(MeekzRoutes.privacy),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.logout_rounded),
          title: const Text(AccountText.signOut),
          onTap: _busy ? null : _signOut,
        ),

        // ── Delete account ───────────────────────────────────────────
        const SizedBox(height: 28),
        const SectionHeader(title: AccountText.deleteTitle),
        const SizedBox(height: 4),
        Text(AccountText.deleteHint, style: text.bodyMedium),
        const SizedBox(height: 8),
        MeekzButton(
          label: AccountText.deleteAccount,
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
      title: const Text(AccountText.giveConsentTitle),
      content: CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _ticked,
        onChanged: (v) => setState(() => _ticked = v ?? false),
        title: const Text(AccountText.agreeBox),
        subtitle: const Text(ConsentText.statement),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(AccountText.cancel),
        ),
        TextButton(
          onPressed: _ticked ? () => Navigator.pop(context, true) : null,
          child: const Text(AccountText.giveConsentConfirm),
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
      setState(() => _problem = AccountText.passwordNeeded);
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
          _problem = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_working,
      child: AlertDialog(
        title: const Text(AccountText.deleteAccountTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(AccountText.deleteAccountMessage),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                enabled: !_working,
                decoration:
                    const InputDecoration(labelText: AccountText.password),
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
            child: const Text(AccountText.cancel),
          ),
          TextButton(
            onPressed: _working ? null : _delete,
            child: const Text(AccountText.deleteAccountConfirm,
                style: TextStyle(color: MeekzColors.danger)),
          ),
        ],
      ),
    );
  }
}

/// Text for the Account screen (gathered here for localisation later).
abstract final class AccountText {
  static const title = 'Account';
  static const back = 'Back';
  static const cancel = 'Cancel';

  static const details = 'Your details';
  static const name = 'Your name';
  static const nameNeeded = 'Please enter your name.';
  static const role = 'I am a';
  static const email = 'Email address';
  static const save = 'Save changes';
  static const saved = 'Your details were saved.';

  static const passwordTitle = 'Password';
  static const passwordHint =
      'We will email you a link to choose a new password.';
  static const sendReset = 'Send password reset email';
  static String resetSent(String email) =>
      'A link to reset your password was sent to $email. Please check the '
      'inbox and the spam folder.';

  static const consentTitle = 'Consent';
  static const consentGiven = 'Consent given';
  static const consentWithdrawn =
      'Consent withdrawn: new screenings are paused';
  static String consentSince(String date) => 'Last changed on $date.';
  static const withdraw = 'Withdraw consent';
  static const withdrawTitle = 'Withdraw consent?';
  static const withdrawMessage = 'New screenings will be blocked until you '
      'give consent again. Results already saved stay in Meekz until you '
      'delete them. You can also delete all your data now.';
  static const withdrawOnly = 'Withdraw only';
  static const withdrawAndDelete = 'Withdraw and delete all data';
  static const withdrawnSaved = 'Consent withdrawn. New screenings are '
      'paused.';
  static const deleteAllTitle = 'Delete all data now?';
  static const deleteAllMessage = 'This deletes every child profile, '
      'including those in the Recycle Bin, and all of their screenings, '
      'game results and reports. Your account stays, so you can sign in '
      'again later. This cannot be undone.';
  static const deleteAllConfirm = 'Delete all data';
  static const allDeleted =
      'Consent withdrawn and all child data deleted permanently.';
  static const giveConsent = 'Give consent again';
  static const giveConsentTitle = 'Give consent';
  static const agreeBox = 'I have read and agree to this statement.';
  static const giveConsentConfirm = 'Give consent';
  static const consentSaved = 'Thank you. Consent was recorded.';

  static const privacy = 'Privacy and about Meekz';
  static const signOut = 'Sign out';

  static const deleteTitle = 'Delete account';
  static const deleteHint = 'Deletes your account, every child profile '
      '(including the Recycle Bin) and all screenings and reports. This '
      'cannot be undone.';
  static const deleteAccount = 'Delete account and all data';
  static const deleteAccountTitle = 'Delete your account?';
  static const deleteAccountMessage = 'Everything you saved in Meekz will '
      'be deleted permanently: your account, all child profiles, and all '
      'screenings and reports. To confirm, please enter your password.';
  static const password = 'Password';
  static const passwordNeeded = 'Please enter your password.';
  static const wrongPassword = ErrorText.wrongPassword;
  static const deleteAccountConfirm = 'Delete everything';
  static const accountDeleted =
      'Your account and all data were deleted permanently.';
}
