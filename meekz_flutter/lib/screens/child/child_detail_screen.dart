import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/app_disclaimer.dart';
import '../../models/app_enums.dart';
import '../../models/child_profile.dart';
import '../../services/app_providers.dart';
import '../../services/app_router.dart';
import '../../services/friendly_error.dart';
import '../../services/meekz_exception.dart';
import '../../services/screening_history_service.dart';
import '../../widgets/child_deletion.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../widgets/start_screening.dart';
import '../../services/app_strings.dart';
import '../../widgets/app_language_scope.dart';

/// One child: details, "Screen again", and every screening with its
/// result. Finished screenings open their past report; an unfinished one
/// opens where it was left.
class ChildDetailScreen extends ConsumerStatefulWidget {
  const ChildDetailScreen({super.key, required this.childId});

  final String childId;

  @override
  ConsumerState<ChildDetailScreen> createState() => _ChildDetailScreenState();
}

class _ChildDetailScreenState extends ConsumerState<ChildDetailScreen> {
  ChildProfile? _child;
  List<HistoryEntry> _entries = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _child == null;
      _error = null;
    });
    try {
      final uid = ref.read(currentUidProvider);
      if (uid == null) throw const MeekzException.text(AppText.errorNoAccess);
      final child = await ref
          .read(childProfileServiceProvider)
          .getChildProfile(userId: uid, childId: widget.childId);
      final entries = await ref
          .read(screeningHistoryServiceProvider)
          .historyForChild(userId: uid, childId: widget.childId);
      if (!mounted) return;
      setState(() {
        _child = child;
        _entries = entries;
      });
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Opens [location] and reloads when the adult comes back.
  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) _load();
  }

  String _sessionPath(String route, HistoryEntry entry) => route
      .replaceAll(':childId', widget.childId)
      .replaceAll(':sessionId', entry.session.sessionId);

  Future<void> _remove(ChildProfile child, _ChildAction action) async {
    final bool removed;
    if (action == _ChildAction.moveToBin) {
      removed = await moveChildToBin(context, ref, child);
    } else {
      removed = await deleteChildForever(context, ref, child);
    }
    // A half-finished permanent deletion also hides the child, so go home.
    if (mounted && (removed || action == _ChildAction.deleteForever)) {
      context.go(MeekzRoutes.dashboard);
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(MeekzRoutes.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final back = IconButton(
      icon: const Icon(Icons.arrow_back_rounded),
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: _back,
    );
    if (_loading) {
      return Scaffold(appBar: AppBar(leading: back), body: const LoadingBody());
    }
    final child = _child;
    if (_error != null || child == null) {
      return Scaffold(
        appBar: AppBar(leading: back),
        body: ErrorBody(message: _error ?? context.tr(AppText.errorGeneral), onRetry: _load),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final latest = latestCompleted(_entries);
    final latestDate = latest?.date;
    final canCompare = comparable(_entries).length >= 2;

    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        leading: back,
        title: Text(child.nameOrNickname),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: ChildDetailText.edit,
            onPressed: () => _open(
                MeekzRoutes.childEdit.replaceAll(':childId', child.childId)),
          ),
          // Removing a child is easy to find here (Phase 1).
          PopupMenuButton<_ChildAction>(
            tooltip: ChildDeletionText.moreOptions,
            onSelected: (action) => _remove(child, action),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _ChildAction.moveToBin,
                child: Text(ChildDeletionText.moveToBin),
              ),
              PopupMenuItem(
                value: _ChildAction.deleteForever,
                child: Text(ChildDeletionText.deleteForever,
                    style: TextStyle(color: MeekzColors.danger)),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
          children: [
            Text(
              ChildDetailText.ageAndLanguage(
                  child.age, _languageName(child.preferredLanguage)),
              style: textTheme.bodyMedium?.copyWith(color: MeekzColors.muted),
            ),
            const SizedBox(height: 16),

            // ── Screen again ───────────────────────────────────────────
            MeekzCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    latestDate == null
                        ? ChildDetailText.notScreened
                        : ChildDetailText.lastScreened(_formatDate(latestDate)),
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  MeekzButton(
                    label: ChildDetailText.startNew,
                    icon: Icons.play_arrow_rounded,
                    onPressed: () async {
                      await startOrResumeScreening(context, ref, child);
                      if (mounted) _load();
                    },
                  ),
                ],
              ),
            ),
            if (canCompare) ...[
              const SizedBox(height: 12),
              MeekzButton(
                label: ChildDetailText.compare,
                icon: Icons.compare_arrows_rounded,
                variant: MeekzButtonVariant.secondary,
                onPressed: () => _open(
                    MeekzRoutes.compare.replaceAll(':childId', child.childId)),
              ),
            ],
            const SizedBox(height: 24),

            // ── History ────────────────────────────────────────────────
            const SectionHeader(title: ChildDetailText.history),
            const SizedBox(height: 12),
            if (_entries.isEmpty)
              Text(ChildDetailText.noHistory,
                  style:
                      textTheme.bodyMedium?.copyWith(color: MeekzColors.muted))
            else
              for (final entry in _entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _HistoryTile(
                    entry: entry,
                    onTap: switch (entry.kind) {
                      HistoryKind.completed || HistoryKind.endedEarly => () =>
                          _open(_sessionPath(MeekzRoutes.report, entry)),
                      HistoryKind.unfinished => () =>
                          _open(_sessionPath(MeekzRoutes.assessment, entry)),
                      HistoryKind.discarded => null,
                    },
                  ),
                ),
            // Indicators on screen are always qualified (Phase 5).
            if (_entries.any((e) => e.classification != null)) ...[
              const SizedBox(height: 14),
              const DisclaimerBanner(text: meekzRequiredDisclaimer),
            ],
          ],
        ),
      ),
    );
  }
}

enum _ChildAction { moveToBin, deleteForever }

String _formatDate(DateTime date) => DateFormat('d MMM yyyy').format(date);

String _languageName(LanguageCode language) => switch (language) {
      LanguageCode.en => 'English',
      LanguageCode.ms => 'Bahasa Melayu',
      LanguageCode.zh => '中文',
    };

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry, required this.onTap});

  final HistoryEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final date = entry.date;
    final classification = entry.classification;
    final reliability = classification?.reliabilityFlag;
    return MeekzCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  date == null ? ChildDetailText.noDate : _formatDate(date),
                  style: textTheme.titleMedium,
                ),
              ),
              _Tag(
                ChildDetailText.kind(entry.kind),
                entry.kind == HistoryKind.discarded
                    ? MeekzColors.muted
                    : MeekzColors.primary,
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right_rounded,
                    color: MeekzColors.muted),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                ChildDetailText.activities(
                    entry.session.domainsCompleted.length),
                style: textTheme.bodyMedium?.copyWith(color: MeekzColors.muted),
              ),
              if (entry.hasReport && classification != null) ...[
                Text(ChildDetailText.overall, style: textTheme.bodyMedium),
                IndicatorPill(indicator: classification.overallIndicator),
              ],
              // Reliability is shown only when it needs attention.
              if (entry.hasReport &&
                  reliability != null &&
                  reliability != ReliabilityFlag.valid)
                _Tag(ChildDetailText.reliability(reliability),
                    MeekzColors.indicatorModerate),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(MeekzRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Text for the child screen (gathered here for localisation later).
abstract final class ChildDetailText {
  static const edit = 'Edit profile';
  static String ageAndLanguage(int age, String language) =>
      'Age $age  ·  $language';
  // "Screen again" wording (user decision, 21 Dec 2026): no advice on when.
  static String lastScreened(String date) => 'Last screened: $date.';
  static const notScreened = 'Not screened yet.';
  static const startNew = 'Start a new screening';
  static const compare = 'Compare two screenings';
  static const history = 'Screening history';
  static const noHistory = 'No screenings yet.';
  static const noDate = 'Date not recorded';
  static const overall = 'Overall indicator';
  static String activities(int done) => '$done of 3 activities';
  static String kind(HistoryKind kind) => switch (kind) {
        HistoryKind.completed => 'Completed',
        HistoryKind.endedEarly => 'Ended early',
        HistoryKind.unfinished => 'Not finished',
        HistoryKind.discarded => 'Discarded',
      };
  // Locked display names: caution = Review needed, invalid = Incomplete.
  static String reliability(ReliabilityFlag flag) => switch (flag) {
        ReliabilityFlag.valid => 'Reliable',
        ReliabilityFlag.caution => 'Review needed',
        ReliabilityFlag.invalid => 'Incomplete',
      };
}
