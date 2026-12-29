import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
      if (mounted) setState(() => _error = friendlyErrorMessage(e, context.language));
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
            tooltip: context.tr(AppText.childEdit),
            onPressed: () => _open(
                MeekzRoutes.childEdit.replaceAll(':childId', child.childId)),
          ),
          // Removing a child is easy to find here (Phase 1).
          PopupMenuButton<_ChildAction>(
            tooltip: context.tr(AppText.deletionMoreOptions),
            onSelected: (action) => _remove(child, action),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _ChildAction.moveToBin,
                child: Text(context.tr(AppText.deletionMoveToBin)),
              ),
              PopupMenuItem(
                value: _ChildAction.deleteForever,
                child: Text(context.tr(AppText.deletionDeleteForever),
                    style: const TextStyle(color: MeekzColors.danger)),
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
              context.tr(AppText.childAgeAndLanguage, {'age': '${child.age}', 'language': languageName(child.preferredLanguage)}),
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
                        ? context.tr(AppText.childNotScreened)
                        : context.tr(AppText.childLastScreened, {'date': formatDate(context.language, latestDate)}),
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  MeekzButton(
                    label: context.tr(AppText.childStartNew),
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
                label: context.tr(AppText.childCompare),
                icon: Icons.compare_arrows_rounded,
                variant: MeekzButtonVariant.secondary,
                onPressed: () => _open(
                    MeekzRoutes.compare.replaceAll(':childId', child.childId)),
              ),
            ],
            const SizedBox(height: 24),

            // ── History ────────────────────────────────────────────────
            SectionHeader(title: context.tr(AppText.childHistory)),
            const SizedBox(height: 12),
            if (_entries.isEmpty)
              Text(context.tr(AppText.childNoHistory),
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

/// The label for each kind of screening in the history list.
AppText historyKindText(HistoryKind kind) => switch (kind) {
      HistoryKind.completed => AppText.historyCompleted,
      HistoryKind.endedEarly => AppText.historyEndedEarly,
      HistoryKind.unfinished => AppText.historyUnfinished,
      HistoryKind.discarded => AppText.historyDiscarded,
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
                  date == null ? context.tr(AppText.dateNotRecorded) : formatDate(context.language, date),
                  style: textTheme.titleMedium,
                ),
              ),
              _Tag(
                context.tr(historyKindText(entry.kind)),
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
                context.tr(AppText.childActivities, {'done': '${entry.session.domainsCompleted.length}'}),
                style: textTheme.bodyMedium?.copyWith(color: MeekzColors.muted),
              ),
              if (entry.hasReport && classification != null) ...[
                Text(context.tr(AppText.overallIndicator), style: textTheme.bodyMedium),
                IndicatorPill(indicator: classification.overallIndicator),
              ],
              // Reliability is shown only when it needs attention.
              if (entry.hasReport &&
                  reliability != null &&
                  reliability != ReliabilityFlag.valid)
                _Tag(context.tr(reliabilityText(reliability)),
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
