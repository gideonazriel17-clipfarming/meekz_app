import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../classification/risk_classification_service.dart';
import '../../game_content/game_instructions.dart';
import '../../game_content/go_no_go.dart';
import '../../game_content/item_banks.dart';
import '../../game_content/question_session.dart';
import '../../game_content/session_scheduler.dart';
import '../../models/app_enums.dart';
import '../../services/app_providers.dart';
import '../../services/app_strings.dart';
import '../../services/game_result_service.dart';
import '../../services/meekz_exception.dart';
import '../../services/prompt_audio.dart';
import '../../services/screening_session_service.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import 'go_no_go_game.dart';
import 'question_round.dart';

// ─── Game Screen ─────────────────────────────────────────────────────────────
//
// Loads the screening session to find its language, then runs:
// - literacy / numeracy: a QuestionRound built from the language's item bank
//   by the SessionScheduler (2 practice items, 10 scored items, 3 repeats,
//   options shuffled every time);
// - attention-related task behaviour: the go/no-go game.
// Prompts and instructions are played through PromptAudio (a no-op player
// until an audio package is approved). The result is saved through
// GameResultService, then the rule-based classification is regenerated.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({
    super.key,
    required this.childId,
    required this.sessionId,
    required this.domain,
  });

  final String childId;
  final String sessionId;
  final String domain;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  late final ScreeningDomain _domain;
  final Random _random = Random();

  LanguageCode? _language;
  List<ScheduledItem>? _schedule; // literacy and numeracy
  List<GoNoGoTrial>? _trials; // attention-related task behaviour
  bool _loadFailed = false;

  bool _hasStarted = false;
  bool _submitting = false;
  bool _saveFailed = false;
  Future<void> Function()? _pendingSave;

  @override
  void initState() {
    super.initState();
    _domain = ScreeningDomainFirestore.fromValue(widget.domain);
    _loadSession();
  }

  Future<void> _loadSession() async {
    try {
      final uid = ref.read(authStateProvider).valueOrNull?.uid;
      if (uid == null) {
        throw const MeekzException('Not signed in');
      }
      final session = await ScreeningSessionService().getSession(
        userId: uid,
        sessionId: widget.sessionId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _language = session.language;
        if (_domain == ScreeningDomain.attention) {
          _trials = buildGoNoGoTrials(_random);
        } else {
          _schedule = SessionScheduler.build(
            itemBankFor(session.language, _domain),
            _random,
          );
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loadFailed = true);
      }
    }
  }

  // ── Saving ─────────────────────────────────────────────────────────────

  void _onQuestionsFinished(QuestionSessionResult r) {
    _startSave(() => _save(
          gameType: _domain.value,
          totalQuestions: r.totalQuestions,
          correctAnswers: r.correctAnswers,
          incorrectAnswers: r.incorrectAnswers,
          averageResponseTimeMs: r.averageResponseTimeMs,
          missedPrompts: r.missedPrompts,
          inactivityCount: r.inactivityCount,
          repeatedErrors: r.repeatedErrors,
          randomResponseFlag: r.randomResponseFlag,
          completionRate: r.completionRate,
          consistencyScore: r.consistencyScore,
        ));
  }

  void _onGoNoGoFinished(GoNoGoMetrics m) {
    _startSave(() => _save(
          gameType: 'go_no_go',
          totalQuestions: m.totalQuestions,
          correctAnswers: m.correctAnswers,
          incorrectAnswers: m.incorrectAnswers,
          averageResponseTimeMs: m.averageResponseTimeMs,
          missedPrompts: m.missedPrompts,
          inactivityCount: m.inactivityCount,
          repeatedErrors: m.repeatedErrors,
          randomResponseFlag: m.randomResponseFlag,
          // Every trial runs to the end, so the task is always complete.
          completionRate: 1.0,
          consistencyScore: null,
          // Stored for description only; the classifier scores `accuracy`
          // (correct / total). User decision, 17 Dec 2026.
          balancedAccuracy: m.accuracy,
        ));
  }

  void _startSave(Future<void> Function() save) {
    _pendingSave = save;
    _runSave();
  }

  Future<void> _runSave() async {
    final save = _pendingSave;
    if (save == null) {
      return;
    }
    setState(() {
      _submitting = true;
      _saveFailed = false;
    });
    try {
      await save();
      if (mounted) {
        context.pop(); // back to the assessment menu
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _saveFailed = true;
        });
      }
    }
  }

  Future<void> _save({
    required String gameType,
    required int totalQuestions,
    required int correctAnswers,
    required int incorrectAnswers,
    required int averageResponseTimeMs,
    required int missedPrompts,
    required int inactivityCount,
    required int repeatedErrors,
    required bool randomResponseFlag,
    required double completionRate,
    required double? consistencyScore,
    double? balancedAccuracy,
  }) async {
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (uid == null) {
      throw const MeekzException('Not signed in');
    }

    await GameResultService().saveGameResult(
      userId: uid,
      sessionId: widget.sessionId,
      childId: widget.childId,
      domain: _domain,
      gameType: gameType,
      totalQuestions: totalQuestions,
      correctAnswers: correctAnswers,
      incorrectAnswers: incorrectAnswers,
      averageResponseTimeMs: averageResponseTimeMs,
      missedPrompts: missedPrompts,
      inactivityCount: inactivityCount,
      repeatedErrors: repeatedErrors,
      randomResponseFlag: randomResponseFlag,
      completed: true,
      completionRate: completionRate,
      consistencyScore: consistencyScore,
      balancedAccuracy: balancedAccuracy,
    );

    // Update session
    final sessionService = ScreeningSessionService();
    final existingSession = await sessionService.getSession(
      userId: uid,
      sessionId: widget.sessionId,
    );
    final updatedDomains =
        {...existingSession.domainsCompleted, _domain}.toList();
    await sessionService.updateDomainsCompleted(
      userId: uid,
      sessionId: widget.sessionId,
      domainsCompleted: updatedDomains,
    );

    // Generate risk classification
    await RiskClassificationService().generateClassification(
      userId: uid,
      sessionId: widget.sessionId,
    );
  }

  // ── Look ───────────────────────────────────────────────────────────────

  Color get _domainAccent => switch (_domain) {
        ScreeningDomain.literacy => MeekzColors.literacy,
        ScreeningDomain.numeracy => MeekzColors.numeracy,
        ScreeningDomain.attention => MeekzColors.attention,
      };

  Color get _domainBg => switch (_domain) {
        ScreeningDomain.literacy => MeekzColors.literacyBg,
        ScreeningDomain.numeracy => MeekzColors.numeracyBg,
        ScreeningDomain.attention => MeekzColors.attentionBg,
      };

  String get _domainEmoji => switch (_domain) {
        ScreeningDomain.literacy => '📚',
        ScreeningDomain.numeracy => '🔢',
        ScreeningDomain.attention => '🎯',
      };

  // Adult-facing interface text follows the app's selected language; the
  // child-facing game buttons follow the session's language (see build).
  String _t(AppText key, [Map<String, String> args = const {}]) =>
      appText(ref.read(selectedLanguageProvider), key, args);

  String get _domainLabel => _t(switch (_domain) {
        ScreeningDomain.literacy => AppText.domainLiteracy,
        ScreeningDomain.numeracy => AppText.domainNumeracy,
        ScreeningDomain.attention => AppText.domainAttention,
      });

  String get _activitySize {
    final schedule = _schedule;
    if (schedule != null) {
      final practice =
          schedule.where((s) => s.kind == SlotKind.practice).length;
      return _t(AppText.gameQuestionSummary, {
        'practice': '$practice',
        'scored': '${schedule.length - practice}',
      });
    }
    return _t(AppText.gameGoNoGoSummary, {
      'practice': '${GoNoGoDesign.practice.length}',
      'scored': '${GoNoGoDesign.scoredTrials}',
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_submitting) {
      return Scaffold(body: LoadingBody(message: _t(AppText.gameSaving)));
    }

    if (_saveFailed) {
      return _ProblemScreen(
        message: _t(AppText.gameSaveFailed),
        retryLabel: _t(AppText.tryAgain),
        backLabel: _t(AppText.back),
        onRetry: _runSave,
        onBack: () => context.pop(),
      );
    }

    if (_loadFailed) {
      return _ProblemScreen(
        message: _t(AppText.gameLoadFailed),
        backLabel: _t(AppText.back),
        onBack: () => context.pop(),
      );
    }

    final language = _language;
    if (language == null) {
      return Scaffold(body: LoadingBody(message: _t(AppText.loading)));
    }

    if (!_hasStarted) {
      return _InstructionScreen(
        domain: _domain,
        domainLabel: _domainLabel,
        domainAccent: _domainAccent,
        activitySize: _activitySize,
        uiLanguage: ref.read(selectedLanguageProvider),
        onStart: () => setState(() => _hasStarted = true),
        onBack: () => context.pop(),
      );
    }

    final audio = ref.read(promptAudioProvider);
    final trials = _trials;
    final schedule = _schedule;

    return Scaffold(
      backgroundColor: MeekzColors.surface,
      appBar: AppBar(
        backgroundColor: MeekzColors.surface,
        title: Row(
          children: [
            Text(_domainEmoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Text(_domainLabel),
          ],
        ),
        leading: const SizedBox.shrink(),
        actions: [
          TextButton(
            onPressed: () => _showExitDialog(),
            child: Text(_t(AppText.exit),
                style: GoogleFonts.quicksand(color: MeekzColors.muted)),
          ),
        ],
      ),
      body: SafeArea(
        child: trials != null
            ? GoNoGoGame(
                trials: trials,
                text: GoNoGoText.forLanguage(language,
                    startButton: appText(language, AppText.start)),
                onFinished: _onGoNoGoFinished,
                onInstructionShown: (key) =>
                    audio.play(instructionClipId(language, key)),
              )
            : QuestionRound(
                schedule: schedule!,
                language: language,
                text: QuestionRoundText(
                  startButton: appText(language, AppText.start),
                  skipButton: appText(language, AppText.gameSkipQuestion),
                  practiceLabel: appText(language, AppText.gamePractice),
                ),
                audio: audio,
                accent: _domainAccent,
                accentBackground: _domainBg,
                onFinished: _onQuestionsFinished,
              ),
      ),
    );
  }

  Future<void> _showExitDialog() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MeekzRadius.xl)),
        title: Text(_t(AppText.gameExitTitle),
            style: GoogleFonts.quicksand(fontWeight: FontWeight.w800)),
        content: Text(
          _t(AppText.gameExitBody),
          style: GoogleFonts.quicksand(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t(AppText.continueLabel)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_t(AppText.exit),
                style: TextStyle(color: MeekzColors.danger)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) context.pop();
  }
}

/// A friendly message instead of a raw error (AGENTS.md: users never see
/// unhandled error messages).
class _ProblemScreen extends StatelessWidget {
  const _ProblemScreen({
    required this.message,
    required this.onBack,
    required this.backLabel,
    this.retryLabel,
    this.onRetry,
  });

  final String message;
  final VoidCallback onBack;
  final String? retryLabel;
  final String backLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MeekzColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  size: 56, color: MeekzColors.muted),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style:
                    GoogleFonts.quicksand(fontSize: 16, color: MeekzColors.ink),
              ),
              const SizedBox(height: 24),
              if (onRetry != null) ...[
                MeekzButton(
                  label: retryLabel!,
                  onPressed: onRetry,
                  icon: Icons.refresh_rounded,
                ),
                const SizedBox(height: 12),
              ],
              MeekzButton(
                label: backLabel,
                onPressed: onBack,
                variant: MeekzButtonVariant.secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InstructionScreen extends StatelessWidget {
  const _InstructionScreen({
    required this.domain,
    required this.domainLabel,
    required this.domainAccent,
    required this.activitySize,
    required this.uiLanguage,
    required this.onStart,
    required this.onBack,
  });

  final ScreeningDomain domain;
  final String domainLabel;
  final Color domainAccent;
  final String activitySize;
  final LanguageCode uiLanguage;
  final VoidCallback onStart;
  final VoidCallback onBack;

  // Adult-facing. Spoken audio is not added yet, so the adult reads each
  // question aloud exactly as written.
  String get _instructions => appText(
      uiLanguage,
      switch (domain) {
        ScreeningDomain.literacy => AppText.gameInstructionLiteracy,
        ScreeningDomain.numeracy => AppText.gameInstructionNumeracy,
        ScreeningDomain.attention => AppText.gameInstructionAttention,
      });

  // Background colour behind the instruction screen header card
  Color get _domainBg => switch (domain) {
        ScreeningDomain.literacy => MeekzColors.literacyBg,
        ScreeningDomain.numeracy => MeekzColors.numeracyBg,
        ScreeningDomain.attention => MeekzColors.attentionBg,
      };

  String get _domainEmoji => switch (domain) {
        ScreeningDomain.literacy => '📚',
        ScreeningDomain.numeracy => '🔢',
        ScreeningDomain.attention => '🎯',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MeekzColors.background,
      appBar: AppBar(
        title: Text(domainLabel),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: onBack,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Colourful hero card — catches children's attention
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _domainBg,
                borderRadius: BorderRadius.circular(MeekzRadius.xl),
                border: Border.all(
                    color: domainAccent.withValues(alpha: 0.4), width: 2),
              ),
              child: Column(
                children: [
                  Text(_domainEmoji, style: const TextStyle(fontSize: 56)),
                  const SizedBox(height: 12),
                  Text(
                    appText(uiLanguage, AppText.gameReadyToBegin),
                    style: GoogleFonts.quicksand(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: MeekzColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    activitySize,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.quicksand(
                        fontSize: 13, color: MeekzColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Instructions box
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: MeekzColors.surface,
                borderRadius: BorderRadius.circular(MeekzRadius.lg),
                border: Border.all(
                    color: domainAccent.withValues(alpha: 0.4), width: 1.5),
              ),
              child: Text(
                _instructions,
                style: GoogleFonts.quicksand(
                  fontSize: 15,
                  color: MeekzColors.ink,
                  height: 1.65,
                ),
              ),
            ),
            const Spacer(),
            MeekzButton(
              label: appText(uiLanguage, AppText.gameStartActivity),
              onPressed: onStart,
              icon: Icons.play_arrow_rounded,
            ),
            const SizedBox(height: 12),
            MeekzButton(
              label: appText(uiLanguage, AppText.back),
              onPressed: onBack,
              variant: MeekzButtonVariant.secondary,
            ),
          ],
        ),
      ),
    );
  }
}
