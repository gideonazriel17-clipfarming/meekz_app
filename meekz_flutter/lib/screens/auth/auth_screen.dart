import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/app_enums.dart';
import '../../services/app_providers.dart';
import '../../services/app_router.dart';
import '../../services/friendly_error.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/app_strings.dart';
import '../../widgets/app_language_scope.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() => _tabIndex = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MeekzColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded, color: MeekzColors.muted),
                    onPressed: () => context.go(MeekzRoutes.onboarding),
                    tooltip: context.tr(AppText.authBackToWelcome),
                  ),
                  Text(
                    context.tr(AppText.back),
                    style: GoogleFonts.quicksand(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: MeekzColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ── Logo block ────────────────────────────────────────────
              Row(
                children: [
                  // Warm-teal rounded logo badge
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: MeekzColors.primary,
                      borderRadius: BorderRadius.circular(MeekzRadius.md),
                      boxShadow: [
                        BoxShadow(
                          color: MeekzColors.primary.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text('M',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Meekz',
                        style: GoogleFonts.quicksand(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: MeekzColors.ink,
                        ),
                      ),
                      Text(
                        context.tr(AppText.authTagline),
                        style: GoogleFonts.quicksand(
                            fontSize: 12, color: MeekzColors.muted),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // ── Tab selector ─────────────────────────────────────────
              Container(
                decoration: BoxDecoration(
                  color: MeekzColors.border.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(MeekzRadius.lg),
                ),
                padding: const EdgeInsets.all(4),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: MeekzColors.surface,
                    borderRadius: BorderRadius.circular(MeekzRadius.md),
                    boxShadow: [
                      BoxShadow(
                        color: MeekzColors.ink.withValues(alpha: 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicatorPadding: EdgeInsets.zero,
                  dividerColor: Colors.transparent,
                  labelColor: MeekzColors.ink,
                  unselectedLabelColor: MeekzColors.muted,
                  labelStyle: GoogleFonts.quicksand(
                      fontWeight: FontWeight.w700, fontSize: 15),
                  tabs: [
                    Tab(text: context.tr(AppText.authSignIn)),
                    Tab(text: context.tr(AppText.authSignUp)),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // ── Form views (no fixed height — grows to fit) ─────────
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _tabIndex == 0
                    ? const _SignInForm(key: ValueKey('signin'))
                    : const _SignUpForm(key: ValueKey('signup')),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton.icon(
                  onPressed: () => context.push(MeekzRoutes.privacy),
                  icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                  label: Text(context.tr(AppText.privacyTitle)),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Sign In Form ─────────────────────────────────────────────────────────────
class _SignInForm extends ConsumerStatefulWidget {
  const _SignInForm({super.key});

  @override
  ConsumerState<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends ConsumerState<_SignInForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(authServiceProvider).login(
            email: _emailCtrl.text,
            password: _passCtrl.text,
          );
      if (mounted) context.go(MeekzRoutes.dashboard);
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _authMessage(context.language, e.code, e.message));
    } catch (_) {
      setState(() => _error = context.tr(AppText.authUnexpected));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MeekzTextField(
            controller: _emailCtrl,
            label: context.tr(AppText.emailAddress),
            keyboardType: TextInputType.emailAddress,
            validator: (v) =>
                v == null || !v.contains('@') ? context.tr(AppText.authEmailInvalid) : null,
          ),
          const SizedBox(height: 14),
          MeekzTextField(
            controller: _passCtrl,
            label: context.tr(AppText.password),
            obscureText: _obscure,
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: MeekzColors.muted,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
            validator: (v) =>
                v == null || v.length < 6 ? context.tr(AppText.authPasswordShort) : null,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _ForgotPasswordDialog(email: _emailCtrl.text),
              ),
              child: Text(context.tr(AppText.forgotLink)),
            ),
          ),
          const SizedBox(height: 8),
          if (_error != null) ...[
            _ErrorCard(_error!),
            const SizedBox(height: 14),
          ],
          MeekzButton(
            label: context.tr(AppText.authSignIn),
            onPressed: _submit,
            isLoading: _loading,
            icon: Icons.login_rounded,
          ),
        ],
      ),
    );
  }
}

/// Sends a link to choose a new password to the email typed.
class _ForgotPasswordDialog extends ConsumerStatefulWidget {
  const _ForgotPasswordDialog({required this.email});
  final String email;

  @override
  ConsumerState<_ForgotPasswordDialog> createState() =>
      _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends ConsumerState<_ForgotPasswordDialog> {
  late final _email = TextEditingController(text: widget.email.trim());
  bool _sending = false;
  String? _message;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _message = context.tr(AppText.errorInvalidEmail));
      return;
    }
    setState(() {
      _sending = true;
      _message = null;
    });
    try {
      await ref.read(authServiceProvider).sendPasswordReset(email);
      if (mounted) {
        setState(() {
          _sent = true;
          _message = context.tr(AppText.forgotSent, {'email': email});
        });
      }
    } catch (e) {
      if (mounted) setState(() => _message = friendlyErrorMessage(e, context.language));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr(AppText.forgotTitle)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr(AppText.forgotHint)),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            enabled: !_sent,
            keyboardType: TextInputType.emailAddress,
            decoration:
                InputDecoration(labelText: context.tr(AppText.emailAddress)),
          ),
          if (_message != null) ...[
            const SizedBox(height: 10),
            Text(_message!,
                style: TextStyle(
                    color: _sent ? MeekzColors.success : MeekzColors.danger)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr(_sent ? AppText.done : AppText.cancel)),
        ),
        if (!_sent)
          TextButton(
            onPressed: _sending ? null : _send,
            child: Text(context.tr(AppText.forgotSend)),
          ),
      ],
    );
  }
}

// ─── Sign Up Form ─────────────────────────────────────────────────────────────
class _SignUpForm extends ConsumerStatefulWidget {
  const _SignUpForm({super.key});

  @override
  ConsumerState<_SignUpForm> createState() => _SignUpFormState();
}

class _SignUpFormState extends ConsumerState<_SignUpForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _consent = false;
  AdultRole _role = AdultRole.parent;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_consent) {
      setState(() => _error = context.tr(AppText.authConsentRequired));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(authServiceProvider).signUpAdult(
            email: _emailCtrl.text,
            password: _passCtrl.text,
            name: _nameCtrl.text,
            role: _role,
            consentAccepted: true,
          );
      if (mounted) context.go(MeekzRoutes.dashboard);
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _authMessage(context.language, e.code, e.message));
    } catch (_) {
      setState(() => _error = context.tr(AppText.authUnexpected));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MeekzTextField(
            controller: _nameCtrl,
            label: context.tr(AppText.authFullName),
            textCapitalization: TextCapitalization.words,
            validator: (v) =>
                v == null || v.trim().isEmpty
                ? context.tr(AppText.authNameRequired)
                : null,
          ),
          const SizedBox(height: 14),
          MeekzTextField(
            controller: _emailCtrl,
            label: context.tr(AppText.emailAddress),
            keyboardType: TextInputType.emailAddress,
            validator: (v) =>
                v == null || !v.contains('@') ? context.tr(AppText.authEmailInvalid) : null,
          ),
          const SizedBox(height: 14),
          MeekzTextField(
            controller: _passCtrl,
            label: context.tr(AppText.password),
            obscureText: _obscure,
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: MeekzColors.muted,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
            validator: (v) =>
                v == null || v.length < 6 ? context.tr(AppText.authPasswordShort) : null,
          ),
          const SizedBox(height: 16),

          // ── Role selector ────────────────────────────────────────────
          Text(
            context.tr(AppText.iAmA),
            style: GoogleFonts.quicksand(
                fontSize: 13,
                color: MeekzColors.muted,
                fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              _RoleChip(
                label: context.tr(AppText.roleParent),
                selected: _role == AdultRole.parent,
                onTap: () => setState(() => _role = AdultRole.parent),
              ),
              _RoleChip(
                label: context.tr(AppText.roleTeacher),
                selected: _role == AdultRole.teacher,
                onTap: () => setState(() => _role = AdultRole.teacher),
              ),
              _RoleChip(
                label: context.tr(AppText.roleCounsellor),
                selected: _role == AdultRole.schoolCounselor,
                onTap: () =>
                    setState(() => _role = AdultRole.schoolCounselor),
              ),
              _RoleChip(
                label: context.tr(AppText.roleSupport),
                selected: _role == AdultRole.supportPersonnel,
                onTap: () =>
                    setState(() => _role = AdultRole.supportPersonnel),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Consent ──────────────────────────────────────────────────
          _ConsentCheckbox(
            value: _consent,
            onChanged: (v) => setState(() => _consent = v ?? false),
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            _ErrorCard(_error!),
            const SizedBox(height: 14),
          ],
          MeekzButton(
            label: context.tr(AppText.authCreateAccount),
            onPressed: _submit,
            isLoading: _loading,
            icon: Icons.person_add_rounded,
          ),
        ],
      ),
    );
  }
}

// ─── Role chip ────────────────────────────────────────────────────────────────
class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: selected ? MeekzColors.primary : MeekzColors.surface,
          borderRadius: BorderRadius.circular(MeekzRadius.pill),
          border: Border.all(
            color: selected ? MeekzColors.primary : MeekzColors.border,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.quicksand(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : MeekzColors.ink,
          ),
        ),
      ),
    );
  }
}

// ─── Consent checkbox ─────────────────────────────────────────────────────────
class _ConsentCheckbox extends StatelessWidget {
  const _ConsentCheckbox({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: value
              ? MeekzColors.primary.withValues(alpha: 0.06)
              : MeekzColors.surface,
          borderRadius: BorderRadius.circular(MeekzRadius.md),
          border: Border.all(
            color: value ? MeekzColors.primary : MeekzColors.border,
            width: value ? 1.5 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: value,
              onChanged: onChanged,
              activeColor: MeekzColors.primary,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.tr(AppText.consentStatement),
                style: GoogleFonts.quicksand(
                  fontSize: 12,
                  color: MeekzColors.muted,
                  height: 1.55,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Error card ───────────────────────────────────────────────────────────────
class _ErrorCard extends StatelessWidget {
  const _ErrorCard(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MeekzColors.indicatorHighBg,
        borderRadius: BorderRadius.circular(MeekzRadius.md),
        border: Border.all(color: MeekzColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: MeekzColors.danger, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.quicksand(
                  color: MeekzColors.danger, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Auth error message helper (unchanged logic) ─────────────────────────────
String _authMessage(LanguageCode language, String code, [String? message]) {
  final normalizedMessage = message?.toLowerCase() ?? '';
  if (normalizedMessage.contains('configuration_not_found')) {
    return appText(language, AppText.authErrNotConfigured);
  }

  return appText(
    language,
    switch (code) {
      'user-not-found' => AppText.authErrUserNotFound,
      'wrong-password' => AppText.authErrWrongPassword,
      'invalid-credential' => AppText.authErrInvalidCredential,
      'email-already-in-use' => AppText.authErrEmailInUse,
      'weak-password' => AppText.authErrWeakPassword,
      'network-request-failed' => AppText.authErrNetwork,
      'internal-error' => AppText.authErrNotConfigured,
      _ => AppText.authErrFailed,
    },
  );
}
