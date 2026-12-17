import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../game_content/game_instructions.dart';
import '../../game_content/question_session.dart';
import '../../game_content/session_scheduler.dart';
import '../../models/app_enums.dart';
import '../../services/prompt_audio.dart';
import '../../widgets/meekz_theme.dart';
import 'go_no_go_game.dart' show MillisecondClock;

/// Interface text the question round shows (supplied by the screen).
class QuestionRoundText {
  const QuestionRoundText({
    required this.startButton,
    required this.skipButton,
    required this.practiceLabel,
  });

  final String startButton;
  final String skipButton;
  final String practiceLabel;
}

/// Runs one literacy or numeracy round from a [SessionScheduler] schedule:
/// practice introduction, practice items with feedback, scored introduction,
/// then the scored items and repeats with no right/wrong feedback.
///
/// Every item prompt is played through [audio] using the item ID as the clip
/// ID. Response time, the 8 s rule and inactivity start when the spoken
/// prompt ends; an answer given while the prompt is still playing is marked
/// as early. When the last slot is answered, [onFinished] is called once.
class QuestionRound extends StatefulWidget {
  const QuestionRound({
    super.key,
    required this.schedule,
    required this.language,
    required this.text,
    required this.onFinished,
    this.audio = const NoOpPromptAudio(),
    this.clock,
    this.accent = MeekzColors.primary,
    this.accentBackground = MeekzColors.surfaceContainerLow,
  });

  final List<ScheduledItem> schedule;
  final LanguageCode language;
  final QuestionRoundText text;
  final ValueChanged<QuestionSessionResult> onFinished;
  final PromptAudio audio;
  final MillisecondClock? clock;
  final Color accent;
  final Color accentBackground;

  @override
  State<QuestionRound> createState() => _QuestionRoundState();
}

enum _Phase { practiceIntro, item, practiceFeedback, between, scoredIntro, finished }

class _QuestionRoundState extends State<QuestionRound> {
  final Stopwatch _stopwatch = Stopwatch();
  late final MillisecondClock _now;
  final List<RecordedAnswer> _answers = [];
  late final int _practiceCount;
  late final int _scoredCount;

  late _Phase _phase;
  int _pos = 0;
  bool _audioPlaying = false;
  int _audioEndMs = 0;
  int _audioToken = 0;
  int _inactivity = 0;
  Timer? _timer;
  Timer? _inactivityTimer;
  InstructionKey _feedback = InstructionKey.questionPracticeCorrect;
  String? _chosen;
  bool _reported = false;

  ScheduledItem get _slot => widget.schedule[_pos];

  @override
  void initState() {
    super.initState();
    _practiceCount =
        widget.schedule.where((s) => s.kind == SlotKind.practice).length;
    _scoredCount = widget.schedule.length - _practiceCount;
    _stopwatch.start();
    _now = widget.clock ?? () => _stopwatch.elapsedMilliseconds;
    _phase = _practiceCount > 0 ? _Phase.practiceIntro : _Phase.scoredIntro;
    WidgetsBinding.instance.addPostFrameCallback((_) => _announce(
        _practiceCount > 0
            ? InstructionKey.questionPracticeIntro
            : InstructionKey.questionScoredIntro));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _inactivityTimer?.cancel();
    _stopwatch.stop();
    widget.audio.stop();
    super.dispose();
  }

  void _announce(InstructionKey key) {
    if (mounted) {
      widget.audio.play(instructionClipId(widget.language, key));
    }
  }

  void _showItem() {
    _timer?.cancel();
    _inactivityTimer?.cancel();
    final token = ++_audioToken;
    final slot = _slot;
    setState(() {
      _phase = _Phase.item;
      _audioPlaying = true;
      _chosen = null;
    });
    widget.audio
        .play(slot.item.id)
        .catchError((Object _) {})
        .whenComplete(() {
      if (!mounted || token != _audioToken) {
        return;
      }
      _audioPlaying = false;
      _audioEndMs = _now();
      if (slot.kind != SlotKind.practice) {
        _inactivityTimer = Timer.periodic(
          const Duration(milliseconds: QuestionDesign.inactivityMs),
          (_) => _inactivity++,
        );
      }
    });
  }

  void _answer(String? option) {
    if (_phase != _Phase.item) {
      return;
    }
    final now = _now();
    final early = _audioPlaying;
    _audioToken++; // a late "audio ended" for this item is now ignored
    _audioPlaying = false;
    _inactivityTimer?.cancel();
    if (early) {
      widget.audio.stop();
    }
    final slot = _slot;
    _answers.add(RecordedAnswer(
      slot: slot,
      selectedOption: option,
      responseTimeMs: early ? 0 : max(0, now - _audioEndMs),
      answeredBeforeAudioEnded: early,
    ));

    if (slot.kind == SlotKind.practice) {
      final key = option == slot.item.correctOption
          ? InstructionKey.questionPracticeCorrect
          : InstructionKey.questionPracticeTryAgain;
      setState(() {
        _phase = _Phase.practiceFeedback;
        _feedback = key;
        _chosen = option;
      });
      _announce(key);
      _timer = Timer(
        const Duration(milliseconds: QuestionDesign.practiceFeedbackMs),
        _next,
      );
    } else {
      setState(() => _phase = _Phase.between);
      _timer = Timer(
        const Duration(milliseconds: QuestionDesign.betweenItemsMs),
        _next,
      );
    }
  }

  void _next() {
    if (!mounted) {
      return;
    }
    final wasPractice = _slot.kind == SlotKind.practice;
    _pos++;
    if (_pos >= widget.schedule.length) {
      _finish();
      return;
    }
    if (wasPractice && _slot.kind != SlotKind.practice) {
      setState(() => _phase = _Phase.scoredIntro);
      _announce(InstructionKey.questionScoredIntro);
      return;
    }
    _showItem();
  }

  void _finish() {
    _timer?.cancel();
    _inactivityTimer?.cancel();
    setState(() => _phase = _Phase.finished);
    _announce(InstructionKey.questionFinished);
    if (_reported) {
      return;
    }
    _reported = true;
    widget.onFinished(scoreQuestionSession(
      answers: _answers,
      inactivityCount: _inactivity,
    ));
  }

  // ── UI ─────────────────────────────────────────────────────────────────

  String _say(InstructionKey key) => instructionText(widget.language, key);

  @override
  Widget build(BuildContext context) {
    return switch (_phase) {
      _Phase.practiceIntro => _Intro(
          text: _say(InstructionKey.questionPracticeIntro),
          button: widget.text.startButton,
          onStart: _showItem,
        ),
      _Phase.scoredIntro => _Intro(
          text: _say(InstructionKey.questionScoredIntro),
          button: widget.text.startButton,
          onStart: _showItem,
        ),
      _Phase.finished => _Done(text: _say(InstructionKey.questionFinished)),
      _Phase.between => Column(children: [_progress()]),
      _Phase.item || _Phase.practiceFeedback => _itemView(context),
    };
  }

  Widget _progress() {
    final isPractice =
        _pos < widget.schedule.length && _slot.kind == SlotKind.practice;
    final scoredIndex = _pos - _practiceCount; // 0-based among scored slots
    final label = isPractice
        ? widget.text.practiceLabel
        : '${min(scoredIndex + 1, _scoredCount)} / $_scoredCount';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          value: isPractice || _scoredCount == 0
              ? 0
              : min(scoredIndex + 1, _scoredCount) / _scoredCount,
          minHeight: 10,
          backgroundColor: widget.accentBackground,
          valueColor: AlwaysStoppedAnimation(widget.accent),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .labelLarge
                ?.copyWith(color: MeekzColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _itemView(BuildContext context) {
    final slot = _slot;
    final showingFeedback = _phase == _Phase.practiceFeedback;
    final theme = Theme.of(context).textTheme;
    return Column(
      children: [
        _progress(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showingFeedback)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _say(_feedback),
                      key: const Key('question_feedback'),
                      textAlign: TextAlign.center,
                      style: theme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: _feedback == InstructionKey.questionPracticeCorrect
                            ? MeekzColors.success
                            : MeekzColors.primary,
                      ),
                    ),
                  ),
                Text(
                  slot.item.prompt,
                  textAlign: TextAlign.center,
                  style: theme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: MeekzColors.ink,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  constraints: const BoxConstraints(minHeight: 120),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: widget.accentBackground,
                    borderRadius: BorderRadius.circular(MeekzRadius.xl),
                    border: Border.all(
                        color: widget.accent.withValues(alpha: 0.45), width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    slot.item.visual,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: MeekzColors.ink,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                for (final option in slot.displayedOptions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OptionTile(
                      key: ValueKey('option_$option'),
                      label: option,
                      accent: widget.accent,
                      // In practice feedback, show the right answer.
                      highlight: showingFeedback &&
                          option == slot.item.correctOption,
                      onTap: showingFeedback ? null : () => _answer(option),
                    ),
                  ),
                TextButton(
                  onPressed: showingFeedback ? null : () => _answer(null),
                  child: Text(widget.text.skipButton),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    super.key,
    required this.label,
    required this.accent,
    required this.highlight,
    required this.onTap,
  });

  final String label;
  final Color accent;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(MeekzRadius.lg);
    return Material(
      color: highlight ? MeekzColors.indicatorLowBg : MeekzColors.surface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: highlight ? MeekzColors.success : MeekzColors.border,
              width: highlight ? 3 : 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 36,
                margin: const EdgeInsets.only(right: 14),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: MeekzColors.ink,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({
    required this.text,
    required this.button,
    required this.onStart,
  });

  final String text;
  final String button;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.hearing_rounded, size: 64, color: MeekzColors.primary),
          const SizedBox(height: 20),
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: MeekzColors.ink,
                  height: 1.35,
                ),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: onStart,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(button),
          ),
        ],
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, size: 72, color: MeekzColors.warning),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: MeekzColors.ink,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
