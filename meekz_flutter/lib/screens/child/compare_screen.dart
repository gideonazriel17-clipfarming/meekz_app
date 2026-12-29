import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../widgets/app_language_scope.dart';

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
      if (mounted) setState(() => _error = friendlyErrorMessage(e, context.language));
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
      title: Text(context.tr(AppText.compareTitle)),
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
            child: Text(context.tr(AppText.compareNeedTwo),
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
          Text(context.tr(AppText.compareIntro), style: textTheme.bodyLarge),
          const SizedBox(height: 16),
          _picker(const ValueKey('compare-earlier'), context.tr(AppText.compareFrom),
              _earlierId, (id) => setState(() => _earlierId = id)),
          const SizedBox(height: 12),
          _picker(const ValueKey('compare-later'), context.tr(AppText.compareTo), _laterId,
              (id) => setState(() => _laterId = id)),
          const SizedBox(height: 20),
          if (pair == null)
            Text(context.tr(AppText.compareChooseDifferent), style: textTheme.bodyLarge)
          else ...[
            MeekzCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(AppText.compareFromTo, {'a': _label(context, pair.$1, withNote: false), 'b': _label(context, pair.$2, withNote: false)}),
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  for (final change in compareEntries(pair.$1, pair.$2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        compareLine(context.language, change.measure, change.from, change.to),
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  for (final entry in [pair.$1, pair.$2])
                    if (entry.classification!.reliabilityFlag !=
                        ReliabilityFlag.valid)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          context.tr(AppText.compareReliability, {
                            'date': _label(context, entry, withNote: false),
                            'status': context.tr(reliabilityText(entry.classification!.reliabilityFlag)),
                          }),
                          style: textTheme.bodyMedium
                              ?.copyWith(color: MeekzColors.indicatorModerate),
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(context.tr(AppText.compareCaution),
                style:
                    textTheme.bodyMedium?.copyWith(color: MeekzColors.muted)),
          ],
          const SizedBox(height: 24),

          // ── Referral guidance prompts (latest completed only) ─────────
          SectionHeader(title: context.tr(AppText.referralGuidanceTitle)),
          const SizedBox(height: 8),
          if (latest != null)
            Text(context.tr(AppText.compareGuidanceFrom, {'date': _label(context, latest, withNote: false)}),
                style:
                    textTheme.bodyMedium?.copyWith(color: MeekzColors.muted)),
          const SizedBox(height: 8),
          MeekzCard(
            child: Text(_guidance ?? context.tr(AppText.compareOpenLatestReport),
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
            child: Text(_label(context, entry)),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

DateTime _dateOf(HistoryEntry entry) =>
    entry.date ?? DateTime.fromMillisecondsSinceEpoch(0);

String _label(BuildContext context, HistoryEntry entry,
    {bool withNote = true}) {
  final date = entry.date;
  final text =
      date == null ? context.tr(AppText.dateNotRecorded) : formatDate(context.language, date);
  return withNote && entry.kind == HistoryKind.endedEarly
      ? '$text ${context.tr(AppText.compareEndedEarlyNote)}'
      : text;
}

/// One line of the comparison in [language], such as
/// "Overall indicator: changed from low to moderate."
String compareLine(LanguageCode language, ComparedMeasure measure,
    IndicatorLevel from, IndicatorLevel to) {
  final name = appText(
      language,
      switch (measure) {
        ComparedMeasure.overall => AppText.overallIndicator,
        ComparedMeasure.literacy => AppText.literacyIndicator,
        ComparedMeasure.numeracy => AppText.numeracyIndicator,
        ComparedMeasure.attention => AppText.attentionIndicator,
      });
  String level(IndicatorLevel l) => appText(language, levelText(l));
  return from == to
      ? appText(language, AppText.compareStayed,
          {'measure': name, 'level': level(to)})
      : appText(language, AppText.compareChanged,
          {'measure': name, 'from': level(from), 'to': level(to)});
}
