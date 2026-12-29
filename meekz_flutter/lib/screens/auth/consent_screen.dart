import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/app_enums.dart';
import '../../services/app_providers.dart';
import '../../services/app_router.dart';
import '../../services/friendly_error.dart';
import '../../services/user_service.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/app_strings.dart';
import '../../widgets/app_language_scope.dart';

/// Shown when a signed-in adult has no profile yet (for example, sign-up
/// was interrupted). Consent is recorded only when the adult ticks the
/// statement here; it is never recorded automatically (user decision,
/// 21 Dec 2026).
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  AdultRole _role = AdultRole.parent;
  bool _ticked = false;
  bool _checking = true;
  bool _saving = false;
  String? _loadError;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  /// A profile may already exist (sign-up was still saving it when the
  /// home screen looked). If so, carry on without changing anything.
  Future<void> _check() async {
    setState(() {
      _checking = true;
      _loadError = null;
    });
    final uid = ref.read(currentUidProvider);
    if (uid == null) {
      return;
    }
    try {
      await ref.read(userServiceProvider).getUserProfile(uid);
      _continue(uid);
    } on MissingUserProfileException {
      final user = ref.read(authStateProvider).valueOrNull;
      if (_nameCtrl.text.isEmpty) {
        _nameCtrl.text = user?.displayName ?? '';
      }
      if (mounted) {
        setState(() => _checking = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _checking = false;
          _loadError = friendlyErrorMessage(e, context.language);
        });
      }
    }
  }

  void _continue(String uid) {
    ref.invalidate(userProfileProvider(uid));
    if (mounted) {
      context.go(MeekzRoutes.dashboard);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (!_ticked) {
      setState(() => _formError = context.tr(AppText.consentMustTick));
      return;
    }
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) {
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      await ref.read(userServiceProvider).createUserProfile(
            userId: user.uid,
            name: _nameCtrl.text,
            email: user.email ?? '',
            role: _role,
            consentAccepted: true,
          );
      _continue(user.uid);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _formError = friendlyErrorMessage(e, context.language);
        });
      }
    }
  }

  Future<void> _signOut() async {
    await ref.read(authServiceProvider).logout();
    if (mounted) {
      context.go(MeekzRoutes.auth);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking && _loadError == null) {
      return const Scaffold(body: LoadingBody());
    }
    if (_loadError != null) {
      return Scaffold(body: ErrorBody(message: _loadError!, onRetry: _check));
    }
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        title: Text(context.tr(AppText.consentTitle)),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(context.tr(AppText.consentIntro), style: textTheme.bodyLarge),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameCtrl,
                decoration:
                    InputDecoration(labelText: context.tr(AppText.yourName)),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? context.tr(AppText.nameNeeded)
                    : null,
              ),
              const SizedBox(height: 20),
              Text(context.tr(AppText.iAmA), style: textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final role in selectableAdultRoles)
                    ChoiceChip(
                      label: Text(context.tr(roleChipText(role))),
                      selected: _role == role,
                      onSelected: (_) => setState(() => _role = role),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              MeekzCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _ticked,
                      onChanged: (v) => setState(() {
                        _ticked = v ?? false;
                        _formError = null;
                      }),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(context.tr(AppText.consentStatement),
                            style: textTheme.bodyMedium),
                      ),
                    ),
                  ],
                ),
              ),
              if (_formError != null) ...[
                const SizedBox(height: 12),
                Text(_formError!,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: MeekzColors.danger)),
              ],
              const SizedBox(height: 24),
              MeekzButton(
                label: context.tr(AppText.consentSave),
                onPressed: _saving ? null : _save,
                icon: Icons.check_rounded,
              ),
              if (_saving) const SlowHint(saving: true),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _saving ? null : _signOut,
                  child: Text(context.tr(AppText.signOut)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
