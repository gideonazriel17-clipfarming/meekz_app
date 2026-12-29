import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../models/app_enums.dart';
import '../../models/risk_classification.dart';
import '../../models/result_summary.dart';
import '../../models/screening_session.dart';
import '../../services/app_providers.dart';
import '../../services/friendly_error.dart';
import '../../services/meekz_exception.dart';
import '../../services/app_router.dart';
import '../../services/template_explanation_service.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/app_strings.dart';

class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({
    super.key,
    required this.childId,
    required this.sessionId,
  });

  final String childId;
  final String sessionId;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  RiskClassification? _classification;
  ResultSummary? _summary;
  ScreeningSession? _session;
  bool _loading = true;
  String? _error;

  /// The AI explanation is being requested (inline, below the indicators).
  bool _writing = false;

  /// The AI explanation could not be produced: show "Explanation
  /// unavailable" and "Try again". There is no template explanation.
  bool _unavailable = false;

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

      // The report is written in the screening's language (the child's
      // preferred language when it started), not the app's language.
      final session = await ref
          .read(screeningSessionServiceProvider)
          .getSession(userId: uid, sessionId: widget.sessionId);

      // The session's one classification (made now for older sessions).
      final classification = await ref
          .read(sessionProgressServiceProvider)
          .ensureClassification(userId: uid, sessionId: widget.sessionId);

      // A saved AI explanation for this classification, if there is one.
      // Old template summaries are not shown: a new AI request replaces them.
      final summary = await ref.read(resultSummaryServiceProvider).getAiSummary(
          userId: uid,
          sessionId: widget.sessionId,
          classificationId: classification.classificationId);

      setState(() {
        _classification = classification;
        _summary = summary;
        _session = session;
      });
    } catch (e) {
      setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    // The indicators are on screen now; the explanation follows below them.
    if (mounted && _error == null && _summary == null) {
      await _requestExplanation();
    }
  }

  /// Asks the Worker for the AI explanation (also used by "Try again").
  /// Saved only when valid, under one ID per classification, so retries
  /// never create a second summary.
  Future<void> _requestExplanation() async {
    final uid = ref.read(currentUidProvider);
    final cls = _classification;
    final session = _session;
    if (uid == null || cls == null || session == null) return;
    setState(() {
      _writing = true;
      _unavailable = false;
    });
    try {
      final summary = await ref.read(resultSummaryServiceProvider).generateAiSummary(
            userId: uid,
            sessionId: widget.sessionId,
            classificationId: cls.classificationId,
            language: session.language,
          );
      if (mounted) setState(() => _summary = summary);
    } catch (_) {
      // Never a raw error: the report stays complete without the explanation.
      if (mounted) setState(() => _unavailable = true);
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: LoadingBody(message: 'Generating report…', saving: true));
    }
    if (_error != null) {
      return Scaffold(body: ErrorBody(message: _error!, onRetry: _load));
    }

    final cls = _classification!;
    final summary = _summary;
    final done = _session?.domainsCompleted.length ?? ScreeningDomain.values.length;
    final language = _session?.language ?? LanguageCode.en;
    // Referral guidance prompts: fixed template text, shown even when the
    // AI explanation is unavailable.
    final guidance = TemplateExplanationService.buildRecommendationText(
      overallIndicator: cls.overallIndicator,
      reliabilityFlag: cls.reliabilityFlag,
      language: language,
    );

    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        title: const Text('Screening Report'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          // Back to where the adult came from (home or the child's screen).
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(MeekzRoutes.dashboard),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 48),
        children: [
          const SizedBox(height: 20),

          // ── Incomplete screening (ended early) ─────────────────────────
          if (done < ScreeningDomain.values.length) ...[
            _IncompleteNotice(done: done),
            const SizedBox(height: 16),
          ],

          // ── Overall indicator banner ───────────────────────────────────
          _OverallBanner(classification: cls),
          const SizedBox(height: 16),

          // ── Reliability notice ────────────────────────────────
          ReliabilityBanner(flag: cls.reliabilityFlag),
          const SizedBox(height: 16),

          // ── Domain breakdown ──────────────────────────────────────────
          SectionHeader(
            title: 'Domain Indicators',
            subtitle: 'Based on completed activities',
          ),
          const SizedBox(height: 14),
          _DomainBreakdown(classification: cls),
          const SizedBox(height: 24),

          // ── AI explanation, one section per domain ───────────────────────
          SectionHeader(title: ReportText.suggestTitle(language)),
          const SizedBox(height: 12),
          _Explanation(
            summary: summary,
            language: language,
            writing: _writing,
            unavailable: _unavailable,
            onTryAgain: _requestExplanation,
          ),
          const SizedBox(height: 24),

          // ── Referral guidance prompts (fixed template text) ───────────
          SectionHeader(title: ReportText.referralTitle(language)),
          const SizedBox(height: 12),
          MeekzCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline_rounded,
                    color: MeekzColors.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    guidance,
                    style: GoogleFonts.quicksand(
                      fontSize: 15,
                      color: MeekzColors.ink,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── Generation date ───────────────────────────────────────────
          if (summary?.createdAt != null)
            Center(
              child: Text(
                'Generated on ${DateFormat('d MMM yyyy').format(summary!.createdAt!)}',
                style:
                    GoogleFonts.quicksand(fontSize: 12, color: MeekzColors.muted),
              ),
            ),
          const SizedBox(height: 24),

          // ── Disclaimer (always visible) ───────────────────────────────
          DisclaimerBanner(text: cls.disclaimer),
          const SizedBox(height: 28),

          // ── Actions ───────────────────────────────────────────────────
          MeekzButton(
            label: 'Back to Dashboard',
            onPressed: () => context.go(MeekzRoutes.dashboard),
            variant: MeekzButtonVariant.secondary,
            icon: Icons.home_rounded,
          ),
        ],
      ),
    );
  }
}

// ─── Overall indicator banner ─────────────────────────────────────────────────
class _OverallBanner extends StatelessWidget {
  const _OverallBanner({required this.classification});
  final RiskClassification classification;

  @override
  Widget build(BuildContext context) {
    final (label, color, bg, icon) = switch (classification.overallIndicator) {
      IndicatorLevel.low => (
          'Low Indicator',
          MeekzColors.indicatorLow,
          MeekzColors.indicatorLowBg,
          Icons.check_circle_outline_rounded,
        ),
      IndicatorLevel.moderate => (
          'Moderate Indicator',
          MeekzColors.indicatorModerate,
          MeekzColors.indicatorModerateBg,
          Icons.info_outline_rounded,
        ),
      IndicatorLevel.high => (
          'High Indicator',
          MeekzColors.indicatorHigh,
          MeekzColors.indicatorHighBg,
          Icons.warning_amber_rounded,
        ),
      IndicatorLevel.inconclusive => (
          'Inconclusive',
          MeekzColors.indicatorNone,
          MeekzColors.indicatorNoneBg,
          Icons.help_outline_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 36),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Overall',
                  style: GoogleFonts.quicksand(
                      fontSize: 12, color: color, fontWeight: FontWeight.w600),
                ),
                Text(
                  label,
                  style: GoogleFonts.quicksand(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Domain breakdown ─────────────────────────────────────────────────────────
class _DomainBreakdown extends StatelessWidget {
  const _DomainBreakdown({required this.classification});
  final RiskClassification classification;

  @override
  Widget build(BuildContext context) {
    final domains = [
      (
        ScreeningDomain.literacy,
        classification.literacyIndicator,
        '📚 Literacy',
        MeekzColors.literacy,
        MeekzColors.literacyBg,
      ),
      (
        ScreeningDomain.numeracy,
        classification.numeracyIndicator,
        '🔢 Numeracy',
        MeekzColors.numeracy,
        MeekzColors.numeracyBg,
      ),
      (
        ScreeningDomain.attention,
        classification.attentionIndicator,
        '🎯 Attention',
        MeekzColors.attention,
        MeekzColors.attentionBg,
      ),
    ];

    return Column(
      children: domains.map((entry) {
        final (domain, indicator, label, color, bg) = entry;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: MeekzColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: MeekzColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: bg, borderRadius: BorderRadius.circular(10)),
                  child: Center(
                    child: Text(
                      label.split(' ')[0],
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label.split(' ').sublist(1).join(' '),
                    style: GoogleFonts.quicksand(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: MeekzColors.ink,
                    ),
                  ),
                ),
                IndicatorPill(indicator: indicator),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Shown when the screening was ended before all three activities were
/// done. The indicators come from the existing rules, which show activities
/// not done as inconclusive.
class _IncompleteNotice extends StatelessWidget {
  const _IncompleteNotice({required this.done});
  final int done;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MeekzColors.indicatorNoneBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MeekzColors.indicatorNone, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.hourglass_bottom_rounded,
              color: MeekzColors.indicatorNone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ReportText.incompleteTitle,
                  style: GoogleFonts.quicksand(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: MeekzColors.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  ReportText.incompleteMessage(done),
                  style: GoogleFonts.quicksand(
                      fontSize: 14, color: MeekzColors.ink, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The explanation block: the AI's three sections, an older one-paragraph
/// AI summary, "writing" while the Worker is asked, or "Explanation
/// unavailable" with "Try again".
class _Explanation extends StatelessWidget {
  const _Explanation({
    required this.summary,
    required this.language,
    required this.writing,
    required this.unavailable,
    required this.onTryAgain,
  });

  final ResultSummary? summary;
  final LanguageCode language;
  final bool writing;
  final bool unavailable;
  final VoidCallback onTryAgain;

  TextStyle get _body =>
      GoogleFonts.quicksand(fontSize: 15, color: MeekzColors.ink, height: 1.6);
  TextStyle get _heading => GoogleFonts.quicksand(
      fontSize: 15, fontWeight: FontWeight.w800, color: MeekzColors.ink);

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    final sections = summary?.domainExplanations;
    if (sections != null) {
      return MeekzCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final domain in ScreeningDomain.values) ...[
              if (domain != ScreeningDomain.values.first)
                const SizedBox(height: 14),
              Text(ReportText.domainHeading(language, domain), style: _heading),
              const SizedBox(height: 4),
              Text(sections.forDomain(domain), style: _body),
            ],
          ],
        ),
      );
    }
    if (summary != null) {
      // An AI summary saved before 22 Dec 2026: one explanation.
      return MeekzCard(child: Text(summary.explanationText, style: _body));
    }
    if (writing || !unavailable) {
      return MeekzCard(
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(ReportText.writing(language), style: _body)),
          ],
        ),
      );
    }
    return MeekzCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ReportText.unavailable(language), style: _heading),
          const SizedBox(height: 4),
          Text(ReportText.unavailableHint(language), style: _body),
          const SizedBox(height: 12),
          MeekzButton(
            label: ReportText.tryAgain(language),
            onPressed: onTryAgain,
            variant: MeekzButtonVariant.secondary,
            icon: Icons.refresh_rounded,
          ),
        ],
      ),
    );
  }
}

/// Text added for app completion (gathered here for localisation later).
///
/// The explanation block and the referral heading follow the SCREENING's
/// language (en, ms, zh), like the report text itself. The Malay (ms) and
/// Chinese (zh) wording below is a DRAFT pending review by native speakers;
/// the Chinese heading for "attention-related task behaviour" is a DRAFT
/// pending the Chinese-language teacher's review.
abstract final class ReportText {
  static String suggestTitle(LanguageCode language) => switch (language) {
        LanguageCode.en => 'What the results suggest',
        LanguageCode.ms => 'Apa yang ditunjukkan oleh keputusan', // DRAFT
        LanguageCode.zh => '结果说明', // DRAFT
      };

  static String domainHeading(LanguageCode language, ScreeningDomain domain) =>
      switch ((language, domain)) {
        (LanguageCode.en, ScreeningDomain.literacy) => 'Literacy-related',
        (LanguageCode.en, ScreeningDomain.numeracy) => 'Numeracy-related',
        (LanguageCode.en, ScreeningDomain.attention) =>
          'Attention-related task behaviour',
        (LanguageCode.ms, ScreeningDomain.literacy) =>
          'Berkaitan literasi', // DRAFT
        (LanguageCode.ms, ScreeningDomain.numeracy) =>
          'Berkaitan numerasi', // DRAFT
        (LanguageCode.ms, ScreeningDomain.attention) =>
          'Tingkah laku tugasan berkaitan perhatian', // DRAFT
        (LanguageCode.zh, ScreeningDomain.literacy) => '读写相关', // DRAFT
        (LanguageCode.zh, ScreeningDomain.numeracy) => '数学相关', // DRAFT
        // DRAFT pending the Chinese-language teacher's review.
        (LanguageCode.zh, ScreeningDomain.attention) => '注意力相关的任务行为',
      };

  static String referralTitle(LanguageCode language) => switch (language) {
        LanguageCode.en => 'Referral guidance prompts',
        LanguageCode.ms => 'Gesaan panduan rujukan', // DRAFT
        LanguageCode.zh => '转介指导提示', // DRAFT
      };

  static String writing(LanguageCode language) => switch (language) {
        LanguageCode.en => 'Writing the explanation…',
        LanguageCode.ms => 'Menyediakan penerangan…', // DRAFT
        LanguageCode.zh => '正在准备说明…', // DRAFT
      };

  static String unavailable(LanguageCode language) => switch (language) {
        LanguageCode.en => 'Explanation unavailable',
        LanguageCode.ms => 'Penerangan tidak tersedia', // DRAFT
        LanguageCode.zh => '暂时无法提供说明', // DRAFT
      };

  static String unavailableHint(LanguageCode language) => switch (language) {
        LanguageCode.en => 'The written explanation could not be prepared just '
            'now. The indicators, referral guidance prompts and disclaimer on '
            'this page are complete.',
        LanguageCode.ms => 'Penerangan bertulis tidak dapat disediakan buat '
            'masa ini. Petunjuk, gesaan panduan rujukan dan penafian di '
            'halaman ini adalah lengkap.', // DRAFT
        LanguageCode.zh => '目前无法生成文字说明。本页的指标、转介指导提示和免责声明是完整的。', // DRAFT
      };

  static String tryAgain(LanguageCode language) => switch (language) {
        LanguageCode.en => 'Try again',
        LanguageCode.ms => 'Cuba lagi', // DRAFT
        LanguageCode.zh => '重试', // DRAFT
      };

  static const incompleteTitle = 'Incomplete screening';
  static String incompleteMessage(int done) =>
      'This screening was ended early: only $done of 3 activities '
      '${done == 1 ? 'was' : 'were'} completed. Activities not completed '
      'are shown as inconclusive, so this report gives a partial picture '
      'only.';
}
