import 'dart:async';

import 'package:flutter/material.dart';

import '../../game_content/game_instructions.dart';
import '../../game_content/go_no_go.dart';
import '../../models/app_enums.dart';
import '../../widgets/meekz_theme.dart';
import '../../widgets/shared_widgets.dart';

/// Returns elapsed milliseconds. Tests pass a fake clock; the app uses a
/// [Stopwatch].
typedef MillisecondClock = int Function();

/// The text the go/no-go game shows. Child instructions come from
/// [instructionText]; [startButton] is interface text supplied by the screen.
class GoNoGoText {
  const GoNoGoText({
    required this.practiceIntro,
    required this.wellDone,
    required this.missedStar,
    required this.tappedNoGo,
    required this.scoredIntro,
    required this.finished,
    required this.startButton,
  });

  factory GoNoGoText.forLanguage(
    LanguageCode language, {
    required String startButton,
  }) {
    String t(InstructionKey key) => instructionText(language, key);
    return GoNoGoText(
      practiceIntro: t(InstructionKey.goNoGoPracticeIntro),
      wellDone: t(InstructionKey.goNoGoWellDone),
      missedStar: t(InstructionKey.goNoGoMissedStar),
      tappedNoGo: t(InstructionKey.goNoGoTappedNoGo),
      scoredIntro: t(InstructionKey.goNoGoScoredIntro),
      finished: t(InstructionKey.goNoGoFinished),
      startButton: startButton,
    );
  }

  final String practiceIntro;
  final String wellDone;
  final String missedStar;
  final String tappedNoGo;
  final String scoredIntro;
  final String finished;
  final String startButton;

  String of(InstructionKey key) => switch (key) {
        InstructionKey.goNoGoPracticeIntro => practiceIntro,
        InstructionKey.goNoGoWellDone => wellDone,
        InstructionKey.goNoGoMissedStar => missedStar,
        InstructionKey.goNoGoTappedNoGo => tappedNoGo,
        InstructionKey.goNoGoScoredIntro => scoredIntro,
        InstructionKey.goNoGoFinished => finished,
        _ => throw ArgumentError.value(key, 'key', 'not a go/no-go line'),
      };
}

/// Runs the go/no-go task for the attention-related task-behaviour domain:
/// an introduction, the practice trials with feedback, a second
/// introduction, then the scored trials with no correctness feedback.
///
/// Each picture shows for [GoNoGoDesign.trialDurationMs]; scored pictures
/// are separated by a blank gap of [GoNoGoDesign.interTrialGapMs]. A tap
/// anywhere on the play area counts; only the first tap in a trial counts,
/// and taps in the gap count for no trial. When the last scored trial ends,
/// [onFinished] is called once with the scored metrics.
class GoNoGoGame extends StatefulWidget {
  const GoNoGoGame({
    super.key,
    required this.trials,
    required this.text,
    required this.onFinished,
    this.clock,
    this.onInstructionShown,
  });

  /// Practice and scored trials, for example from [buildGoNoGoTrials].
  final List<GoNoGoTrial> trials;
  final GoNoGoText text;
  final ValueChanged<GoNoGoMetrics> onFinished;
  final MillisecondClock? clock;

  /// Called whenever an instruction or feedback line appears, so the screen
  /// can play its audio.
  final ValueChanged<InstructionKey>? onInstructionShown;

  @override
  State<GoNoGoGame> createState() => _GoNoGoGameState();
}

enum _Phase {
  practiceIntro,
  practiceTrial,
  practiceFeedback,
  scoredIntro,
  scoredTrial,
  gap,
  finished,
}

class _GoNoGoGameState extends State<GoNoGoGame> {
  late final List<GoNoGoTrial> _practice;
  late final List<GoNoGoTrial> _scored;
  final Stopwatch _stopwatch = Stopwatch();
  late final MillisecondClock _now;
  final List<GoNoGoResponse> _responses = [];

  _Phase _phase = _Phase.practiceIntro;
  int _pos = 0;
  int _onsetMs = 0;
  bool _tapped = false;
  int _lastTouchMs = 0;
  int _inactivity = 0;
  InstructionKey _feedback = InstructionKey.goNoGoWellDone;
  Timer? _timer;
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    _practice = widget.trials.where((t) => t.isPractice).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    _scored = widget.trials.where((t) => !t.isPractice).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    _stopwatch.start();
    _now = widget.clock ?? () => _stopwatch.elapsedMilliseconds;
    // After the first frame, so a listener may safely call setState.
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _announce(InstructionKey.goNoGoPracticeIntro));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _announce(InstructionKey key) {
    if (mounted) {
      widget.onInstructionShown?.call(key);
    }
  }

  // ── Practice ───────────────────────────────────────────────────────────

  void _startPractice() {
    if (_practice.isEmpty) {
      _showScoredIntro();
      return;
    }
    _pos = 0;
    _showTrial(_Phase.practiceTrial);
  }

  void _showTrial(_Phase phase) {
    _timer?.cancel();
    setState(() {
      _phase = phase;
      _tapped = false;
      _onsetMs = _now();
    });
    _timer = Timer(
      const Duration(milliseconds: GoNoGoDesign.trialDurationMs),
      _onTrialTimeout,
    );
  }

  void _onTrialTimeout() {
    if (!mounted) {
      return;
    }
    if (_phase == _Phase.practiceTrial) {
      _showPracticeFeedback(tapped: false);
    } else if (_phase == _Phase.scoredTrial) {
      _endScoredTrial();
    }
  }

  void _showPracticeFeedback({required bool tapped}) {
    final isGo = _practice[_pos].stimulus.isGo;
    final key = isGo
        ? (tapped ? InstructionKey.goNoGoWellDone : InstructionKey.goNoGoMissedStar)
        : (tapped ? InstructionKey.goNoGoTappedNoGo : InstructionKey.goNoGoWellDone);
    _timer?.cancel();
    setState(() {
      _phase = _Phase.practiceFeedback;
      _feedback = key;
    });
    _announce(key);
    _timer = Timer(
      const Duration(milliseconds: GoNoGoDesign.practiceFeedbackMs),
      () {
        if (!mounted) {
          return;
        }
        _pos++;
        if (_pos < _practice.length) {
          _showTrial(_Phase.practiceTrial);
        } else {
          _showScoredIntro();
        }
      },
    );
  }

  // ── Scored block ───────────────────────────────────────────────────────

  void _showScoredIntro() {
    setState(() => _phase = _Phase.scoredIntro);
    _announce(InstructionKey.goNoGoScoredIntro);
  }

  void _startScored() {
    if (_scored.isEmpty) {
      _finish();
      return;
    }
    _pos = 0;
    _lastTouchMs = _now();
    _showTrial(_Phase.scoredTrial);
  }

  void _endScoredTrial() {
    final now = _now();
    if (!_tapped) {
      _responses
          .add(GoNoGoResponse(trialIndex: _scored[_pos].index, tapped: false));
    }
    if (now - _lastTouchMs >= GoNoGoDesign.inactivityMs) {
      _inactivity++;
      _lastTouchMs = now;
    }
    if (_pos == _scored.length - 1) {
      _finish();
      return;
    }
    setState(() => _phase = _Phase.gap);
    _timer = Timer(
      const Duration(milliseconds: GoNoGoDesign.interTrialGapMs),
      () {
        if (!mounted) {
          return;
        }
        _pos++;
        _showTrial(_Phase.scoredTrial);
      },
    );
  }

  void _finish() {
    _timer?.cancel();
    setState(() => _phase = _Phase.finished);
    _announce(InstructionKey.goNoGoFinished);
    if (_reported) {
      return;
    }
    _reported = true;
    widget.onFinished(scoreGoNoGo(
      trials: widget.trials,
      responses: _responses,
      inactivityCount: _inactivity,
    ));
  }

  // ── Taps ───────────────────────────────────────────────────────────────

  void _onTapDown() {
    final now = _now();
    switch (_phase) {
      case _Phase.practiceTrial:
        if (!_tapped) {
          _tapped = true;
          _showPracticeFeedback(tapped: true);
        }
      case _Phase.scoredTrial:
        _lastTouchMs = now;
        if (!_tapped) {
          setState(() => _tapped = true);
          _responses.add(GoNoGoResponse(
            trialIndex: _scored[_pos].index,
            tapped: true,
            reactionTimeMs: now - _onsetMs,
          ));
        }
      case _Phase.gap:
        _lastTouchMs = now;
      case _Phase.practiceIntro:
      case _Phase.practiceFeedback:
      case _Phase.scoredIntro:
      case _Phase.finished:
        break;
    }
  }

  // ── UI ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return switch (_phase) {
      _Phase.practiceIntro => _Intro(
          text: widget.text.practiceIntro,
          button: widget.text.startButton,
          onStart: _startPractice,
        ),
      _Phase.scoredIntro => _Intro(
          text: widget.text.scoredIntro,
          button: widget.text.startButton,
          onStart: _startScored,
        ),
      _Phase.practiceFeedback => _Message(
          text: widget.text.of(_feedback),
          positive: _feedback == InstructionKey.goNoGoWellDone,
        ),
      _Phase.finished => _Message(text: widget.text.finished, positive: true),
      _Phase.practiceTrial || _Phase.scoredTrial || _Phase.gap => _playArea(),
    };
  }

  Widget _playArea() {
    final trial = _phase == _Phase.practiceTrial
        ? _practice[_pos]
        : (_phase == _Phase.scoredTrial ? _scored[_pos] : null);
    return GestureDetector(
      key: const Key('gng_tap_area'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _onTapDown(),
      child: SizedBox.expand(
        child: Center(
          child: trial == null
              ? const SizedBox.shrink()
              : AnimatedScale(
                  // A small "press" when a scored tap lands; no right/wrong
                  // feedback in the scored block.
                  scale: _tapped ? 0.85 : 1.0,
                  duration: const Duration(milliseconds: 120),
                  child: _Stimulus(stimulus: trial.stimulus),
                ),
        ),
      ),
    );
  }
}

class _Stimulus extends StatelessWidget {
  const _Stimulus({required this.stimulus});

  final GoNoGoStimulus stimulus;

  String get _emoji => switch (stimulus) {
        GoNoGoStimulus.star => '⭐',
        GoNoGoStimulus.moon => '🌙',
        GoNoGoStimulus.cloud => '☁️',
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('gng_stimulus_${stimulus.name}'),
      width: 220,
      height: 220,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        // Same background for every picture, so colour gives no clue.
        color: MeekzColors.surfaceContainerLow,
        shape: BoxShape.circle,
      ),
      child: Text(_emoji, style: const TextStyle(fontSize: 120)),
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
    final style = Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: MeekzColors.ink,
          height: 1.35,
        );
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('⭐  🌙  ☁️',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 48)),
          const SizedBox(height: 20),
          Text(text, textAlign: TextAlign.center, style: style),
          const SizedBox(height: 12),
          const ReadAloudHint(),
          const SizedBox(height: 20),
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

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.positive});

  final String text;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              positive ? Icons.star_rounded : Icons.info_outline_rounded,
              size: 72,
              color: positive ? MeekzColors.warning : MeekzColors.primary,
            ),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: MeekzColors.ink,
                  ),
            ),
            const SizedBox(height: 12),
            const ReadAloudHint(),
          ],
        ),
      ),
    );
  }
}
