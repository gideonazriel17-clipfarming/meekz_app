import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/child_profile.dart';
import '../../models/app_enums.dart';
import '../../services/data_deletion_service.dart';
import '../../services/friendly_error.dart';
import '../../services/user_service.dart';
import '../../widgets/start_screening.dart';
import '../../services/app_providers.dart';
import '../../services/app_router.dart';
import '../../widgets/child_deletion.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/app_strings.dart';
import '../../widgets/app_language_scope.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateProvider);

    return authAsync.when(
      loading: () => const Scaffold(body: LoadingBody()),
      error: (e, _) => Scaffold(
          body: ErrorBody(
              message: friendlyErrorMessage(e, context.language),
              onRetry: () => ref.invalidate(authStateProvider))),
      data: (user) {
        if (user == null) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => context.go(MeekzRoutes.auth));
          return const Scaffold(body: LoadingBody());
        }

        return _DashboardContent(uid: user.uid);
      },
    );
  }
}

class _DashboardContent extends ConsumerWidget {
  const _DashboardContent({required this.uid});
  final String uid;

  void _showRecycleBin(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: MeekzColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(MeekzRadius.xl)),
      ),
      builder: (context) {
        return _RecycleBinSheet(uid: uid);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider(uid));
    final childrenAsync = ref.watch(childrenProvider(uid));

    // No profile means consent was never given: ask for it, never assume
    // it (user decision, 21 Dec 2026).
    if (profileAsync.error is MissingUserProfileException) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go(MeekzRoutes.consent);
      });
    }

    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        title: const Text('Meekz'),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: context.tr(AppText.accountTitle),
            onPressed: () => context.push(MeekzRoutes.account),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: context.tr(AppText.signOut),
            onPressed: () async {
              await ref.read(authServiceProvider).logout();
              if (context.mounted) context.go(MeekzRoutes.auth);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(MeekzRoutes.childNew),
        backgroundColor: MeekzColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(context.tr(AppText.addChild),
            style: GoogleFonts.quicksand(fontWeight: FontWeight.w700)),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MeekzRadius.xl)),
      ),
      body: RefreshIndicator(
        color: MeekzColors.primary,
        onRefresh: () async {
          ref.invalidate(userProfileProvider(uid));
          ref.invalidate(childrenProvider(uid));
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
          children: [
            // ── Greeting ────────────────────────────────────────────────
            profileAsync.when(
              loading: () => const _GreetingShimmer(),
              error: (_, __) => const SizedBox.shrink(),
              data: (profile) => _GreetingHeader(
                name: profile.name.split(' ').first,
                role: profile.role,
              ),
            ),
            // Withdrawn consent pauses new screenings (Phase 4).
            if (profileAsync.valueOrNull?.consentAccepted == false) ...[
              const SizedBox(height: 12),
              MeekzCard(
                color: MeekzColors.indicatorModerateBg,
                onTap: () => context.push(MeekzRoutes.account),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        color: MeekzColors.warning),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(context.tr(AppText.consentGateNotice))),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),

            // ── Children list ────────────────────────────────────────────
            SectionHeader(
              title: context.tr(AppText.dashboardChildren),
              subtitle: context.tr(AppText.dashboardChildrenHint),
              trailing: IconButton(
                icon: const Icon(Icons.delete_sweep_rounded, color: MeekzColors.muted, size: 24),
                tooltip: context.tr(AppText.dashboardRecycleBin),
                onPressed: () => _showRecycleBin(context, ref),
              ),
            ),
            const SizedBox(height: 16),
            childrenAsync.when(
              loading: () => LoadingBody(
                  message: context.tr(AppText.dashboardLoadingProfiles)),
              error: (e, _) => ErrorBody(
                message: friendlyErrorMessage(e, context.language),
                onRetry: () => ref.invalidate(childrenProvider(uid)),
              ),
              data: (children) => children.isEmpty
                  ? _EmptyChildState(uid: uid)
                  : Column(
                      children: children
                          .map((child) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _ChildCard(child: child, uid: uid),
                              ))
                          .toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Greeting header ──────────────────────────────────────────────────────────
class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({required this.name, required this.role});
  final String name;
  final AdultRole role;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          // Warm green gradient header — welcoming, professional.
          gradient: LinearGradient(
            colors: [
              MeekzColors.primary.withValues(alpha: 0.92),
              MeekzColors.primaryDark,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(MeekzRadius.xl),
          boxShadow: [
            BoxShadow(
              color: MeekzColors.primary.withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(AppText.dashboardHello, {'name': name}),
                    style: GoogleFonts.quicksand(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr(roleFullText(role)),
                    style: GoogleFonts.quicksand(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.8)),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(MeekzRadius.pill),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.3), width: 1.5),
              ),
              child: Text(
                context.tr(roleFullText(role)),
                style: GoogleFonts.quicksand(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Child card ───────────────────────────────────────────────────────────────
class _ChildCard extends ConsumerWidget {
  const _ChildCard({required this.child, required this.uid});
  final ChildProfile child;
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final langLabel = languageName(child.preferredLanguage);

    // Tapping a child opens their screen: details, history and reports.
    return MeekzCard(
      onTap: () => context.push(
          MeekzRoutes.childDetail.replaceAll(':childId', child.childId)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Coloured avatar circle
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      MeekzColors.literacy,
                      MeekzColors.numeracy,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(MeekzRadius.md),
                ),
                child: Center(
                  child: Text(
                    child.nameOrNickname.isNotEmpty
                        ? child.nameOrNickname[0].toUpperCase()
                        : '?',
                    style: GoogleFonts.quicksand(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.nameOrNickname,
                      style: GoogleFonts.quicksand(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: MeekzColors.ink,
                      ),
                    ),
                    Text(
                      context.tr(AppText.childAgeAndLanguage,
                          {'age': '${child.age}', 'language': langLabel}),
                      style: GoogleFonts.quicksand(
                          fontSize: 13, color: MeekzColors.muted),
                    ),
                  ],
                ),
              ),
              // Edit icon
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    color: MeekzColors.muted, size: 20),
                onPressed: () => context.push(
                  MeekzRoutes.childEdit.replaceAll(':childId', child.childId),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: MeekzColors.border.withValues(alpha: 0.7)),
          const SizedBox(height: 12),
          MeekzButton(
            label: context.tr(AppText.dashboardStartScreening),
            onPressed: () => startOrResumeScreening(context, ref, child),
            icon: Icons.play_arrow_rounded,
          ),
        ],
      ),
    );
  }
}

// ─── Empty state ──────────────────────────────────────────────────────────────
class _EmptyChildState extends StatelessWidget {
  const _EmptyChildState({required this.uid});
  final String uid;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            // Pastel illustration container
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: MeekzColors.pastelBlue,
                borderRadius: BorderRadius.circular(MeekzRadius.xl),
              ),
              child: const Center(
                  child: Text('👶', style: TextStyle(fontSize: 56))),
            ),
            const SizedBox(height: 20),
            Text(
              context.tr(AppText.dashboardNoChildren),
              style: GoogleFonts.quicksand(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: MeekzColors.ink),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(AppText.dashboardNoChildrenHint),
              textAlign: TextAlign.center,
              style: GoogleFonts.quicksand(fontSize: 14, color: MeekzColors.muted),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: 220,
              child: MeekzButton(
                label: context.tr(AppText.addChild),
                onPressed: () => context.push(MeekzRoutes.childNew),
                icon: Icons.add_rounded,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Greeting shimmer ─────────────────────────────────────────────────────────
class _GreetingShimmer extends StatelessWidget {
  const _GreetingShimmer();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Container(
        height: 100,
        decoration: BoxDecoration(
          color: MeekzColors.border.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(MeekzRadius.xl),
        ),
      ),
    );
  }
}

// ─── Recycle Bin Bottom Sheet ────────────────────────────────────────────────
class _RecycleBinSheet extends ConsumerStatefulWidget {
  const _RecycleBinSheet({required this.uid});
  final String uid;

  @override
  ConsumerState<_RecycleBinSheet> createState() => _RecycleBinSheetState();
}

class _RecycleBinSheetState extends ConsumerState<_RecycleBinSheet> {
  bool _tidying = true;
  Object? _tidyProblem; // the error; shown in the interface language

  String get uid => widget.uid;

  @override
  void initState() {
    super.initState();
    _tidy();
  }

  /// Finishes deletions that were cut off and deletes profiles that have
  /// been here for 30 days or more (client-side, so only when the bin is
  /// opened: a documented limitation).
  Future<void> _tidy() async {
    try {
      await ref.read(dataDeletionServiceProvider).tidyRecycleBin(userId: uid);
    } catch (e) {
      _tidyProblem = e;
    }
    ref.invalidate(deletedChildrenProvider(uid));
    if (mounted) setState(() => _tidying = false);
  }

  /// Tries the tidy-up and the list again (for example, after the
  /// connection returns).
  void _retry() {
    setState(() {
      _tidying = true;
      _tidyProblem = null;
    });
    _tidy();
  }

  Future<void> _restore(ChildProfile child) async {
    try {
      await ref
          .read(childProfileServiceProvider)
          .restoreChildProfile(userId: uid, childId: child.childId);
      ref.invalidate(childrenProvider(uid));
      ref.invalidate(deletedChildrenProvider(uid));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(AppText.dashboardRestored,
                  {'name': child.nameOrNickname}),
              style: GoogleFonts.quicksand(),
            ),
            backgroundColor: MeekzColors.primary,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(e, context.language),
              style: GoogleFonts.quicksand(),
            ),
            backgroundColor: MeekzColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final deletedAsync = ref.watch(deletedChildrenProvider(uid));

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${context.tr(AppText.dashboardRecycleBin)} ♻️',
                  style: GoogleFonts.quicksand(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: MeekzColors.ink,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              binExplainerText(context.language),
              style: GoogleFonts.quicksand(
                fontSize: 13,
                color: MeekzColors.muted,
              ),
            ),
            if (_tidyProblem != null) ...[
              const SizedBox(height: 8),
              Text(
                friendlyErrorMessage(_tidyProblem!, context.language),
                style: GoogleFonts.quicksand(
                    fontSize: 13, color: MeekzColors.danger),
              ),
            ],
            const SizedBox(height: 20),
            Flexible(
              child: _tidying
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : deletedAsync.when(
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      // Compact: the sheet has little room.
                      error: (err, _) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            friendlyErrorMessage(err),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.quicksand(
                                color: MeekzColors.danger),
                          ),
                          TextButton(
                            onPressed: _retry,
                            child: Text(context.tr(AppText.tryAgain)),
                          ),
                        ],
                      ),
                      data: (deletedList) {
                        if (deletedList.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 36),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('♻️',
                                      style: TextStyle(fontSize: 40)),
                                  const SizedBox(height: 12),
                                  Text(
                                    context.tr(AppText.dashboardBinEmpty),
                                    style: GoogleFonts.quicksand(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: MeekzColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return ListView.builder(
                          shrinkWrap: true,
                          itemCount: deletedList.length,
                          itemBuilder: (context, idx) => _BinItem(
                            child: deletedList[idx],
                            onRestore: () => _restore(deletedList[idx]),
                            onDeleteForever: () => deleteChildForever(
                                context, ref, deletedList[idx]),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BinItem extends StatelessWidget {
  const _BinItem({
    required this.child,
    required this.onRestore,
    required this.onDeleteForever,
  });

  final ChildProfile child;
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  @override
  Widget build(BuildContext context) {
    final deletedAt = child.deletedAt;
    final status = child.deletionPending
        ? context.tr(AppText.deletionPending)
        : deletedAt == null
            ? null
            : context.tr(AppText.deletionGoesOn, {
                'date': formatDate(
                    context.language,
                    deletedAt.add(const Duration(
                        days: DataDeletionService.recycleBinDays))),
              });
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MeekzColors.surface,
        borderRadius: BorderRadius.circular(MeekzRadius.md),
        border: Border.all(color: MeekzColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: MeekzColors.muted.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(MeekzRadius.sm),
                ),
                child: const Center(
                  child: Text('👶', style: TextStyle(fontSize: 18)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.nameOrNickname,
                      style: GoogleFonts.quicksand(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: MeekzColors.ink,
                      ),
                    ),
                    Text(
                      context.tr(AppText.childAge, {'age': '${child.age}'}),
                      style: GoogleFonts.quicksand(
                        fontSize: 12,
                        color: MeekzColors.muted,
                      ),
                    ),
                    if (status != null)
                      Text(
                        status,
                        style: GoogleFonts.quicksand(
                          fontSize: 12,
                          color: child.deletionPending
                              ? MeekzColors.danger
                              : MeekzColors.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              // A half-deleted profile cannot be restored.
              if (!child.deletionPending)
                TextButton.icon(
                  onPressed: onRestore,
                  icon: const Icon(Icons.restore_from_trash_rounded, size: 16),
                  label: Text(
                    context.tr(AppText.dashboardRestore),
                    style: GoogleFonts.quicksand(fontWeight: FontWeight.w700),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: MeekzColors.primary,
                  ),
                ),
              TextButton.icon(
                onPressed: onDeleteForever,
                icon: const Icon(Icons.delete_forever_rounded, size: 16),
                label: Text(
                  child.deletionPending
                      ? context.tr(AppText.deletionFinishDeleting)
                      : context.tr(AppText.deletionDeleteForever),
                  style: GoogleFonts.quicksand(fontWeight: FontWeight.w700),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: MeekzColors.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
