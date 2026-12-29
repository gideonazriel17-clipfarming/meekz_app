import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/app_disclaimer.dart';
import '../../models/app_enums.dart';
import '../../services/app_providers.dart';
import '../../services/app_router.dart';
import '../../services/friendly_error.dart';
import '../../services/meekz_exception.dart';
import '../../services/screening_history_service.dart';
import '../../services/template_explanation_service.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/app_strings.dart';

/// Compares two finished screenings of one child, indicator by indicator,
/// in neutral words ("changed from moderate to low"). Referral guidance
/// prompts always come from the latest completed screening only (user
/// decision, 21 Dec 2026), whichever two are compared.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key, required this.childId});

  final String childId;

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  List<HistoryEntry> _choices = const [];
  String? _earlierId;
  String? _laterId;
  HistoryEntry? _latest;
  String? _guidance;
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
      if (uid == null) throw const MeekzException.text(AppText.errorNoAccess);
      final entries = await ref
          .read(screeningHistoryServiceProvider)
          .historyForChild(userId: uid, childId: widget.childId);
      final choices = comparable(entries);
      final latest = latestCompleted(entries);
      final guidance = latest == null ? null : await _guidanceFor(uid, latest);
      if (!mounted) return;
      setState(() {
        _choices = choices;
        _latest = latest;
        _guidance = guidance;
        if (choices.length >= 2) {
          _laterId = choices[0].session.sessionId;
          _earlierId = choices[1].session.sessionId;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The latest screening's saved referral guidance, or the local template
  /// for its result if no summary was saved. Nothing is written here.
  Future<String?> _guidanceFor(String uid, HistoryEntry latest) async {
    final summary = await ref
        .read(resultSummaryServiceProvider)
        .getSummaryForSession(userId: uid, sessionId: latest.session.sessionId);
    if (summary != null) return summary.recommendationText;
    final classification = latest.classification;
    if (classification == null) return null;
    return const TemplateExplanationService()
        .build(
          classification: classification,
          language: latest.session.language,
        )
        .recommendationText;
  }

  HistoryEntry? _find(String? id) {
    for (final entry in _choices) {
      if (entry.session.sessionId == id) return entry;
    }
    return null;
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context
          .go(MeekzRoutes.childDetail.replaceAll(':childId', widget.childId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final appBar = AppBar(
      title: const Text(CompareText.title),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: _back,
      ),
    );
    if (_loading) {
      return Scaffold(appBar: appBar, body: const LoadingBody());
    }
    if (_error != null) {
      return Scaffold(
          appBar: appBar, body: ErrorBody(message: _error!, onRetry: _load));
    }
    if (_choices.length < 2) {
      return Scaffold(
        appBar: appBar,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(CompareText.needTwo,
                textAlign: TextAlign.center, style: textTheme.bodyLarge),
          ),
        ),
      );
    }

    final a = _find(_earlierId);
    final b = _find(_laterId);
    // Order the two by date, whichever box each was chosen in.
    final pair = (a == null || b == null || a == b)
        ? null
        : (_dateOf(a).isAfter(_dateOf(b)) ? (b, a) : (a, b));
    final latest = _latest;

    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: appBar,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
        children: [
          Text(CompareText.intro, style: textTheme.bodyLarge),
          const SizedBox(height: 16),
          _picker(const ValueKey('compare-earlier'), CompareText.from,
              _earlierId, (id) => setState(() => _earlierId = id)),
          const SizedBox(height: 12),
          _picker(const ValueKey('compare-later'), CompareText.to, _laterId,
              (id) => setState(() => _laterId = id)),
          const SizedBox(height: 20),
          if (pair == null)
            Text(CompareText.chooseDifferent, style: textTheme.bodyLarge)
          else ...[
            MeekzCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    CompareText.fromTo(_label(pair.$1, withNote: false),
                        _label(pair.$2, withNote: false)),
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  for (final change in compareEntries(pair.$1, pair.$2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        CompareText.line(
                            change.measure, change.from, change.to),
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  for (final entry in [pair.$1, pair.$2])
                    if (entry.classification!.reliabilityFlag !=
                        ReliabilityFlag.valid)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          CompareText.reliability(
                              _label(entry, withNote: false),
                              entry.classification!.reliabilityFlag),
                          style: textTheme.bodyMedium
                              ?.copyWith(color: MeekzColors.indicatorModerate),
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(CompareText.caution,
                style:
                    textTheme.bodyMedium?.copyWith(color: MeekzColors.muted)),
          ],
          const SizedBox(height: 24),

          // ── Referral guidance prompts (latest completed only) ─────────
          const SectionHeader(title: CompareText.guidanceTitle),
          const SizedBox(height: 8),
          if (latest != null)
            Text(CompareText.guidanceFrom(_label(latest, withNote: false)),
                style:
                    textTheme.bodyMedium?.copyWith(color: MeekzColors.muted)),
          const SizedBox(height: 8),
          MeekzCard(
            child: Text(_guidance ?? CompareText.openLatestReport,
                style: textTheme.bodyMedium),
          ),
          const SizedBox(height: 24),
          const DisclaimerBanner(text: meekzRequiredDisclaimer),
        ],
      ),
    );
  }

  Widget _picker(
      Key key, String label, String? value, ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      key: key,
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final entry in _choices)
          DropdownMenuItem(
            value: entry.session.sessionId,
            child: Text(_label(entry)),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

DateTime _dateOf(HistoryEntry entry) =>
    entry.date ?? DateTime.fromMillisecondsSinceEpoch(0);

String _label(HistoryEntry entry, {bool withNote = true}) {
  final date = entry.date;
  final text =
      date == null ? CompareText.noDate : DateFormat('d MMM yyyy').format(date);
  return withNote && entry.kind == HistoryKind.endedEarly
      ? '$text ${CompareText.endedEarlyNote}'
      : text;
}

/// Text for the comparison screen (gathered here for localisation later).
/// Neutral on purpose: it says what changed, never better or worse.
abstract final class CompareText {
  static const title = 'Compare screenings';
  static const intro =
      'Choose two finished screenings to see how each indicator compares.';
  static const from = 'Earlier screening';
  static const to = 'Later screening';
  static const noDate = 'Date not recorded';
  static const endedEarlyNote = '(ended early)';
  static const needTwo =
      'Two finished screenings are needed before they can be compared.';
  static const chooseDifferent = 'Choose two different screenings.';
  static String fromTo(String a, String b) => 'From $a to $b';
  static String measure(ComparedMeasure m) => switch (m) {
        ComparedMeasure.overall => 'Overall indicator',
        ComparedMeasure.literacy => 'Literacy-related indicator',
        ComparedMeasure.numeracy => 'Numeracy-related indicator',
        ComparedMeasure.attention =>
          'Attention-related task-behaviour indicator',
      };
  static String level(IndicatorLevel l) => switch (l) {
        IndicatorLevel.low => 'low',
        IndicatorLevel.moderate => 'moderate',
        IndicatorLevel.high => 'high',
        IndicatorLevel.inconclusive => 'inconclusive',
      };
  static String line(
          ComparedMeasure m, IndicatorLevel from, IndicatorLevel to) =>
      from == to
          ? '${measure(m)}: stayed ${level(to)}.'
          : '${measure(m)}: changed from ${level(from)} to ${level(to)}.';
  static String reliability(String date, ReliabilityFlag flag) =>
      'Reliability on $date: '
      '${flag == ReliabilityFlag.invalid ? 'Incomplete' : 'Review needed'}.';
  static const caution = 'A change between two screenings can have many '
      'causes, such as how the child felt on the day. Indicators are '
      'preliminary and are best read together with what you see day to day.';
  static const guidanceTitle = 'Referral guidance prompts';
  static String guidanceFrom(String date) =>
      'Based on the latest completed screening only ($date).';
  static const openLatestReport =
      'Open the latest report to see its referral guidance prompts.';
}
