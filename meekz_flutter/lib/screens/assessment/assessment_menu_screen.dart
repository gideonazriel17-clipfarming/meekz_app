import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/app_enums.dart';
import '../../models/risk_classification.dart';
import '../../models/screening_session.dart';
import '../../services/app_providers.dart';
import '../../services/friendly_error.dart';
import '../../services/meekz_exception.dart';
import '../../services/app_router.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';

class AssessmentMenuScreen extends ConsumerStatefulWidget {
  const AssessmentMenuScreen({
    super.key,
    required this.childId,
    required this.sessionId,
  });

  final String childId;
  final String sessionId;

  @override
  ConsumerState<AssessmentMenuScreen> createState() =>
      _AssessmentMenuScreenState();
}

class _AssessmentMenuScreenState extends ConsumerState<AssessmentMenuScreen> {
  ScreeningSession? _session;
  RiskClassification? _classification;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final uid = ref.read(currentUidProvider);
      if (uid == null) throw const MeekzException(AssessmentText.signedOut);

      // Also repairs a save that was interrupted after the game result was
      // stored, so that activity shows as done.
      final session = await ref.read(sessionProgressServiceProvider).loadSession(
        userId: uid,
        sessionId: widget.sessionId,
      );
      RiskClassification? classification;
      try {
        classification = await ref
            .read(riskClassificationServiceProvider)
            .getClassificationForSession(
          userId: uid,
          sessionId: widget.sessionId,
        );
      } catch (_) {
        // No classification yet — that's fine
      }

      setState(() {
        _session = session;
        _classification = classification;
      });
    } catch (e) {
      setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _completeSession() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;

    setState(() => _loading = true);
    try {
      await ref.read(screeningSessionServiceProvider).completeSession(
        userId: uid,
        sessionId: widget.sessionId,
      );
      if (mounted) _openReport();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e)),
          backgroundColor: MeekzColors.danger,
        ));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: LoadingBody(message: 'Loading session…'));
    }
    if (_error != null) {
      return Scaffold(body: ErrorBody(message: _error!, onRetry: _load));
    }

    final session = _session!;
    final completed = session.domainsCompleted;
    final allDone = completed.length == ScreeningDomain.values.length;
    if (!session.isOpen) {
      return _ClosedSession(
        finished: session.status != ScreeningSessionStatus.invalid,
        onReport: _openReport,
      );
    }

    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        title: const Text('Assessment'),
        // Leaving keeps the screening open, so it can be resumed later.
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          // Back to where the adult came from (home or the child's screen).
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(MeekzRoutes.dashboard),
        ),
        actions: [
          TextButton(
            onPressed: () => _discardSession(),
            child: Text(
              AssessmentText.discard,
              style: GoogleFonts.quicksand(
                  color: MeekzColors.danger, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
        children: [
          // ── Progress overview ──────────────────────────────────────────
          _ProgressHeader(
              completed: completed.length,
              total: ScreeningDomain.values.length),
          const SizedBox(height: 24),

          SectionHeader(
            title: 'Screening Domains',
            subtitle:
                'Complete all three activities to generate a full report.',
          ),
          const SizedBox(height: 16),

          // ── Domain cards ───────────────────────────────────────────────
          ...ScreeningDomain.values.map((domain) {
            final isDone = completed.contains(domain);
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _DomainCard(
                domain: domain,
                isDone: isDone,
                classification: _classification,
                onStart: () => _startGame(domain),
              ),
            );
          }),

          const SizedBox(height: 16),

          // ── View Report CTA ────────────────────────────────────────────
          AnimatedOpacity(
            opacity: allDone ? 1.0 : 0.4,
            duration: const Duration(milliseconds: 300),
            child: MeekzButton(
              label: 'View Full Report',
              onPressed: allDone ? _completeSession : null,
              icon: Icons.bar_chart_rounded,
            ),
          ),

          if (!allDone) ...[
            const SizedBox(height: 10),
            Center(
              child: Text(
                '${ScreeningDomain.values.length - completed.length} domain(s) remaining',
                style:
                    GoogleFonts.quicksand(fontSize: 13, color: MeekzColors.muted),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                AssessmentText.leaveHint,
                textAlign: TextAlign.center,
                style:
                    GoogleFonts.quicksand(fontSize: 13, color: MeekzColors.muted),
              ),
            ),
            // Phase 3: a partial report, clearly labelled as incomplete.
            if (completed.isNotEmpty) ...[
              const SizedBox(height: 16),
              Center(
                child: TextButton.icon(
                  onPressed: _endEarly,
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text(AssessmentText.endEarly),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  void _startGame(ScreeningDomain domain) async {
    await context.push(
      MeekzRoutes.game
          .replaceAll(':childId', widget.childId)
          .replaceAll(':sessionId', widget.sessionId)
          .replaceAll(':domain', domain.value),
    );
    if (mounted) {
      _load();
    }
  }

  void _openReport() {
    context.pushReplacement(
      MeekzRoutes.report
          .replaceAll(':childId', widget.childId)
          .replaceAll(':sessionId', widget.sessionId),
    );
  }

  Future<bool> _ask({
    required String title,
    required String message,
    required String cancel,
    required String confirm,
  }) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MeekzRadius.xl)),
        title: Text(title,
            style: GoogleFonts.quicksand(fontWeight: FontWeight.w800)),
        content: Text(message, style: GoogleFonts.quicksand(fontSize: 14)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirm, style: TextStyle(color: MeekzColors.danger)),
          ),
        ],
      ),
    );
    return answer == true;
  }

  /// Discards the screening (after asking): it is closed and never makes a
  /// report. Going back instead keeps it open.
  Future<void> _discardSession() async {
    final confirmed = await _ask(
      title: AssessmentText.discardTitle,
      message: AssessmentText.discardMessage,
      cancel: AssessmentText.keep,
      confirm: AssessmentText.discardConfirm,
    );
    final uid = ref.read(currentUidProvider);
    if (!confirmed || uid == null || !mounted) return;
    try {
      await ref
          .read(sessionProgressServiceProvider)
          .discard(userId: uid, sessionId: widget.sessionId);
      if (mounted) context.go(MeekzRoutes.dashboard);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e)),
          backgroundColor: MeekzColors.danger,
        ));
      }
    }
  }

  /// Ends the screening now (after asking) and opens its report, which is
  /// labelled as incomplete.
  Future<void> _endEarly() async {
    final done = _session?.domainsCompleted.length ?? 0;
    final confirmed = await _ask(
      title: AssessmentText.endEarlyTitle,
      message: AssessmentText.endEarlyMessage(done),
      cancel: AssessmentText.keepPlaying,
      confirm: AssessmentText.endEarlyConfirm,
    );
    final uid = ref.read(currentUidProvider);
    if (!confirmed || uid == null || !mounted) return;
    setState(() => _loading = true);
    try {
      await ref
          .read(sessionProgressServiceProvider)
          .endEarly(userId: uid, sessionId: widget.sessionId);
      if (mounted) _openReport();
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(e)),
          backgroundColor: MeekzColors.danger,
        ));
      }
    }
  }
}

/// A screening that is already finished or discarded: nothing to play.
class _ClosedSession extends StatelessWidget {
  const _ClosedSession({required this.finished, required this.onReport});

  final bool finished;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        title: const Text('Assessment'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => context.go(MeekzRoutes.dashboard),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                finished ? AssessmentText.closedFinished : AssessmentText.closedDiscarded,
                textAlign: TextAlign.center,
                style: GoogleFonts.quicksand(fontSize: 16, color: MeekzColors.ink),
              ),
              const SizedBox(height: 20),
              if (finished)
                MeekzButton(
                  label: AssessmentText.viewReport,
                  onPressed: onReport,
                  icon: Icons.bar_chart_rounded,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Progress header ──────────────────────────────────────────────────────────
class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({required this.completed, required this.total});
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = completed / total;
    // Colour the progress bar based on how far along the child is.
    final barColor = completed == total
        ? MeekzColors.indicatorLow
        : completed == 0
            ? MeekzColors.attention
            : MeekzColors.secondary;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        // Warm gradient matches the brand header on dashboard.
        gradient: LinearGradient(
          colors: [
            MeekzColors.primary.withValues(alpha: 0.90),
            MeekzColors.primaryDark,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(MeekzRadius.xl),
        boxShadow: [
          BoxShadow(
            color: MeekzColors.primary.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$completed of $total domains completed',
                  style: GoogleFonts.quicksand(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              Text(
                '${(pct * 100).toInt()}%',
                style: GoogleFonts.quicksand(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.3),
              valueColor: AlwaysStoppedAnimation(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Domain card ──────────────────────────────────────────────────────────────
class _DomainCard extends StatelessWidget {
  const _DomainCard({
    required this.domain,
    required this.isDone,
    required this.onStart,
    this.classification,
  });

  final ScreeningDomain domain;
  final bool isDone;
  final VoidCallback onStart;
  final RiskClassification? classification;

  String get _domainEmoji => switch (domain) {
        ScreeningDomain.literacy => '📚',
        ScreeningDomain.numeracy => '🔢',
        ScreeningDomain.attention => '🎯',
      };

  String get _domainLabel => switch (domain) {
        ScreeningDomain.literacy => 'Literacy',
        ScreeningDomain.numeracy => 'Numeracy',
        ScreeningDomain.attention => 'Attention',
      };

  String get _domainDescription => switch (domain) {
        ScreeningDomain.literacy =>
          'Reading patterns, phonics awareness, and letter recognition.',
        ScreeningDomain.numeracy =>
          'Number sense, counting, and basic arithmetic.',
        ScreeningDomain.attention =>
          'Sustained focus, impulse control, and task consistency.',
      };

  Color get _accentColor => switch (domain) {
        ScreeningDomain.literacy => MeekzColors.literacy,
        ScreeningDomain.numeracy => MeekzColors.numeracy,
        ScreeningDomain.attention => MeekzColors.attention,
      };

  Color get _accentBg => switch (domain) {
        ScreeningDomain.literacy => MeekzColors.literacyBg,
        ScreeningDomain.numeracy => MeekzColors.numeracyBg,
        ScreeningDomain.attention => MeekzColors.attentionBg,
      };

  IndicatorLevel? get _indicator => switch (domain) {
        ScreeningDomain.literacy => classification?.literacyIndicator,
        ScreeningDomain.numeracy => classification?.numeracyIndicator,
        ScreeningDomain.attention => classification?.attentionIndicator,
      };

  @override
  Widget build(BuildContext context) {
    return MeekzCard(
      child: Row(
        children: [
          // Coloured domain icon
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _accentBg,
              borderRadius: BorderRadius.circular(MeekzRadius.lg),
              border: Border.all(color: _accentColor.withValues(alpha: 0.35)),
            ),
            child: Center(
              child: Text(_domainEmoji, style: const TextStyle(fontSize: 28)),
            ),
          ),
          const SizedBox(width: 14),

          // Info column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _domainLabel,
                      style: GoogleFonts.quicksand(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: MeekzColors.ink,
                      ),
                    ),
                    if (isDone) ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.check_circle_rounded,
                          color: MeekzColors.success, size: 17),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _domainDescription,
                  style: GoogleFonts.quicksand(
                      fontSize: 12, color: MeekzColors.muted, height: 1.4),
                ),
                if (isDone && _indicator != null) ...[
                  const SizedBox(height: 8),
                  IndicatorPill(indicator: _indicator!),
                ],
              ],
            ),
          ),

          const SizedBox(width: 10),

          // Each activity is played once per screening (user decision,
          // 21 Dec 2026: Redo removed), so a finished one shows Done.
          if (isDone)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _accentBg,
                borderRadius: BorderRadius.circular(MeekzRadius.md),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, size: 16, color: _accentColor),
                  const SizedBox(width: 4),
                  Text(
                    AssessmentText.done,
                    style: GoogleFonts.quicksand(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _accentColor),
                  ),
                ],
              ),
            )
          else
            ElevatedButton(
              onPressed: onStart,
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(MeekzRadius.md),
                ),
                elevation: 0,
              ),
              child: Text(
                'Start',
                style:
                    GoogleFonts.quicksand(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}

/// Text added for app completion (gathered here for localisation later).
abstract final class AssessmentText {
  static const done = 'Done';
  static const signedOut = 'Please sign in again.';
  static const leaveHint = 'You can leave and come back later. Finished '
      'activities are saved.';
  static const discard = 'Discard';
  static const discardTitle = 'Discard this screening?';
  static const discardMessage = 'The activities already played in this '
      'screening will not be used in any report, and it cannot be '
      'continued. To keep it for later, go back instead.';
  static const keep = 'Keep it';
  static const discardConfirm = 'Discard';
  static const endEarly = 'End early and see report';
  static const endEarlyTitle = 'End the screening now?';
  static String endEarlyMessage(int done) =>
      '$done of 3 activities ${done == 1 ? 'is' : 'are'} done. The report '
      'will show the activities not done as inconclusive, and this '
      'screening cannot be continued afterwards.';
  static const keepPlaying = 'Keep playing';
  static const endEarlyConfirm = 'End and see report';
  static const closedFinished = 'This screening is finished.';
  static const closedDiscarded =
      'This screening was discarded. Start a new screening from the home '
      'screen.';
  static const viewReport = 'View report';
}
