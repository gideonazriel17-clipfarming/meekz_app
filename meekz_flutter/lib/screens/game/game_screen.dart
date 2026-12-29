import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../game_content/game_instructions.dart';
import '../../game_content/go_no_go.dart';
import '../../game_content/tap_session.dart';
import '../../models/app_enums.dart';
import '../../services/app_providers.dart';
import '../../services/friendly_error.dart';
import '../../services/meekz_exception.dart';
import '../../services/prompt_audio.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';
import 'go_no_go_game.dart';
import 'tap_game_session.dart';
import '../../services/app_strings.dart';
import '../../widgets/app_language_scope.dart';

// ─── Game Screen ─────────────────────────────────────────────────────────────
//
// Loads the screening session to find its language, then runs:
// - literacy / numeracy: the tap-target games (TapGameSession). Literacy is
//   Sound Catcher (letters, then pictures); numeracy is Which has more?,
//   Count and tap, and Find the number. Every round is scheduled by the
//   SessionScheduler (practice first, tile order shuffled every time,
//   3 repeats per domain at least 4 trials later). QuestionRound (the
//   earlier multiple-choice round) is kept in the code but not used;
//
// - attention-related task behaviour: the go/no-go game.
// Prompts and instructions are played through PromptAudio (a no-op player
// until an audio package is approved). The result is saved through
// GameResultService, then SessionProgressService marks the activity done
// and, after the third activity, makes the session's one rule-based
// classification. An activity already done cannot be opened again.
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
  TapSessionPlan? _tapPlan; // literacy and numeracy
  List<GoNoGoTrial>? _trials; // attention-related task behaviour
  String? _loadProblem;
  bool _canRetryLoad = false;

  bool _hasStarted = false;
  bool _submitting = false;
  bool _saveFailed = false;
  Future<void> Function()? _pendingSave;

  // Set once the game result is stored, so Try again only repeats the
  // steps after it and never stores the same result twice.
  bool _resultSaved = false;

  @override
  void initState() {
    super.initState();
    _domain = ScreeningDomainFirestore.fromValue(widget.domain);
    _loadSession();
  }

  Future<void> _loadSession() async {
    try {
      final uid = ref.read(currentUidProvider);
      if (uid == null) {
        throw const MeekzException.text(AppText.errorNoAccess);
      }
      // Withdrawn consent blocks playing (no new data is recorded).
      final profile = await ref.read(userServiceProvider).getUserProfile(uid);
      if (!profile.consentAccepted) {
        throw const MeekzException.text(AppText.consentGateBlocked);
      }
      // Refuses an activity that is already done, or a screening that is
      // finished or discarded.
      final session =
          await ref.read(sessionProgressServiceProvider).checkCanPlay(
                userId: uid,
                sessionId: widget.sessionId,
                domain: _domain,
              );
      if (!mounted) {
        return;
      }
      setState(() {
        _language = session.language;
        if (_domain == ScreeningDomain.attention) {
          _trials = buildGoNoGoTrials(_random);
        } else {
          _tapPlan = TapSessionPlan.build(session.language, _domain, _random);
        }
      });
    } on MeekzException catch (e) {
      if (mounted) {
        setState(() => _loadProblem = friendlyErrorMessage(e, context.language));
      }
    } catch (e) {
      // A connection problem says so, and can be retried.
      if (mounted) {
        setState(() {
          _loadProblem =
              e is FirebaseException ? friendlyErrorMessage(e, context.language) : context.tr(AppText.gameLoadFailed);
          _canRetryLoad = true;
        });
      }
    }
  }

  void _retryLoad() {
    setState(() {
      _loadProblem = null;
      _canRetryLoad = false;
    });
    _loadSession();
  }

  // ── Saving ─────────────────────────────────────────────────────────────

  void _onTapGamesFinished(TapSessionResult result) {
    final r = result.scores;
    _startSave(() => _save(
          gameType: _tapPlan!.gameType,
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
          // Error types, response times and per-trial detail for the
          // report. Unscored: the classifier reads only the fields above.
          extraFields: result.extraFields(),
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
          // Trial detail for the report explanation (unscored).
          extraFields: m.extraFields(),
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
    Map<String, Object?>? extraFields,
  }) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) {
      throw const MeekzException.text(AppText.errorNoAccess);
    }

    if (!_resultSaved) {
      await ref.read(gameResultServiceProvider).saveGameResult(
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
          extraFields: extraFields,
      );
      _resultSaved = true;
    }

    // Marks the activity done; after the third, makes the classification.
    await ref.read(sessionProgressServiceProvider).recordDomainFinished(
      userId: uid,
      sessionId: widget.sessionId,
      domain: _domain,
    );
  }

  // ── Look ───────────────────────────────────────────────────────────────

  Color get _domainAccent => switch (_domain) {
        ScreeningDomain.literacy => MeekzColors.literacy,
        ScreeningDomain.numeracy => MeekzColors.numeracy,
        ScreeningDomain.attention => MeekzColors.attention,
      };

  String get _domainEmoji => switch (_domain) {
        ScreeningDomain.literacy => '📚',
        ScreeningDomain.numeracy => '🔢',
        ScreeningDomain.attention => '🎯',
      };

  String get _domainLabel => _t(domainText(_domain));

  String get _activitySize {
    final plan = _tapPlan;
    if (plan != null) {
      return _t(AppText.gameSizeTap, {
        'rounds': '${plan.rounds.length}',
        'practice': '${plan.practiceCount}',
        'turns': '${plan.scoredSlotCount}',
      });
    }
    return _t(AppText.gameSizeGoNoGo, {
      'practice': '${GoNoGoDesign.practice.length}',
      'pictures': '${GoNoGoDesign.scoredTrials}',
    });
  }

  /// Text in the child's language once the screening is loaded (the app's
  /// language before that). Also used by the exit dialog, which sits above
  /// this screen's AppLanguageScope.
  String _t(AppText key, [Map<String, String> args = const {}]) =>
      appText(_language ?? context.language, key, args);

  @override
  Widget build(BuildContext context) {
    // Games use the child's language (the screening's language), so the
    // screen gets its own AppLanguageScope as soon as that is known.
    final language = _language;
    final screen = Builder(builder: _buildScreen);
    return language == null
        ? screen
        : AppLanguageScope(language: language, child: screen);
  }

  Widget _buildScreen(BuildContext context) {
    if (_submitting) {
      // Back is ignored while the result is being saved.
      return PopScope(
        canPop: false,
        child: Scaffold(
            body: LoadingBody(
                message: context.tr(AppText.gameSaving), saving: true)),
      );
    }

    if (_saveFailed) {
      return _ProblemScreen(
        message: context.tr(AppText.gameSaveFailed),
        retryLabel: context.tr(AppText.tryAgain),
        onRetry: _runSave,
        onBack: () => context.pop(),
      );
    }

    final loadProblem = _loadProblem;
    if (loadProblem != null) {
      return _ProblemScreen(
        message: loadProblem,
        retryLabel: _canRetryLoad ? context.tr(AppText.tryAgain) : null,
        onRetry: _canRetryLoad ? _retryLoad : null,
        onBack: () => context.pop(),
      );
    }

    final language = _language;
    if (language == null) {
      return Scaffold(body: LoadingBody(message: context.tr(AppText.loading)));
    }

    if (!_hasStarted) {
      return _InstructionScreen(
        domain: _domain,
        domainLabel: _domainLabel,
        domainAccent: _domainAccent,
        activitySize: _activitySize,
        onStart: () => setState(() => _hasStarted = true),
        onBack: () => context.pop(),
      );
    }

    final audio = ref.read(promptAudioProvider);
    final trials = _trials;

    // Mid-game, the phone's back button asks first, like Exit. Leaving
    // never saves a partial result: results are saved only when a game
    // finishes.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _showExitDialog();
      },
      child: Scaffold(
        backgroundColor: MeekzColors.surface,
        appBar: AppBar(
          backgroundColor: MeekzColors.surface,
          title: Row(
            children: [
              Text(_domainEmoji, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              // The locked domain names are long in some languages: the
              // name shrinks to fit rather than being cut off.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(_domainLabel),
                ),
              ),
            ],
          ),
          leading: const SizedBox.shrink(),
          actions: [
            TextButton(
              onPressed: () => _showExitDialog(),
              child: Text(context.tr(AppText.gameExit),
                  style: GoogleFonts.quicksand(color: MeekzColors.muted)),
            ),
          ],
        ),
        body: SafeArea(
          child: trials != null
              ? GoNoGoGame(
                  trials: trials,
                  text: GoNoGoText.forLanguage(language,
                      startButton: appText(language, AppText.gameStart)),
                  onFinished: _onGoNoGoFinished,
                  onInstructionShown: (key) =>
                      audio.play(instructionClipId(language, key)),
                )
              : TapGameSession(
                  plan: _tapPlan!,
                  text: TapGameText(
                    startButton: appText(language, AppText.gameStart),
                    nextButton: appText(language, AppText.gameNext),
                    skipButton: appText(language, AppText.gameSkip),
                    practiceLabel: appText(language, AppText.gamePractice),
                  ),
                  audio: audio,
                  onFinished: _onTapGamesFinished,
                ),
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
          _t(AppText.gameExitMessage),
          style: GoogleFonts.quicksand(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t(AppText.gameContinue)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_t(AppText.gameExit),
                style: const TextStyle(color: MeekzColors.danger)),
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
    this.retryLabel,
    this.onRetry,
  });

  final String message;
  final VoidCallback onBack;
  final String? retryLabel;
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
                  label: retryLabel ?? context.tr(AppText.tryAgain),
                  onPressed: onRetry,
                  icon: Icons.refresh_rounded,
                ),
                const SizedBox(height: 12),
              ],
              MeekzButton(
                label: context.tr(AppText.back),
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
    required this.onStart,
    required this.onBack,
  });

  final ScreeningDomain domain;
  final String domainLabel;
  final Color domainAccent;
  final String activitySize;
  final VoidCallback onStart;
  final VoidCallback onBack;

  // Adult-facing. Spoken audio is not added yet, so the adult reads each
  // prompt aloud exactly as written.
  AppText get _instructions => switch (domain) {
        ScreeningDomain.literacy => AppText.gameInstructionsLiteracy,
        ScreeningDomain.numeracy => AppText.gameInstructionsNumeracy,
        ScreeningDomain.attention => AppText.gameInstructionsAttention,
      };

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
                    context.tr(AppText.gameReady),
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
                context.tr(_instructions),
                style: GoogleFonts.quicksand(
                  fontSize: 15,
                  color: MeekzColors.ink,
                  height: 1.65,
                ),
              ),
            ),
            const Spacer(),
            MeekzButton(
              label: context.tr(AppText.gameStartActivity),
              onPressed: onStart,
              icon: Icons.play_arrow_rounded,
            ),
            const SizedBox(height: 12),
            MeekzButton(
              label: context.tr(AppText.back),
              onPressed: onBack,
              variant: MeekzButtonVariant.secondary,
            ),
          ],
        ),
      ),
    );
  }
}
