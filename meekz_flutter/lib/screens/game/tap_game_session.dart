import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../game_content/game_instructions.dart';
import '../../game_content/question_session.dart' show QuestionDesign;
import '../../game_content/session_scheduler.dart';
import '../../game_content/tap_session.dart';
import '../../game_content/tap_target_items.dart';
import '../../models/app_enums.dart';
import '../../services/prompt_audio.dart';
import '../../widgets/meekz_buddy.dart';
import '../../widgets/meekz_theme.dart';
import 'go_no_go_game.dart' show MillisecondClock;
import 'tap_tiles.dart';
import '../../widgets/shared_widgets.dart';

export 'tap_tiles.dart' show TapTargetTile;

/// Interface text the tap games show (supplied by the screen).
class TapGameText {
  const TapGameText({
    required this.startButton,
    required this.nextButton,
    required this.skipButton,
    required this.practiceLabel,
  });

  final String startButton;
  final String nextButton;
  final String skipButton;
  final String practiceLabel;
}

/// Plays every round of a [TapSessionPlan] (literacy: Sound Catcher letters
/// then pictures; numeracy: Which has more?, Count and tap, Find the number).
///
/// Each round: the character introduces it → practice trials WITH feedback
/// (the right tile is shown) → "now it is your turn" → scored trials and
/// repeats with NO right/wrong feedback → three stars for finishing the
/// round (stars are never based on answers) → Next.
///
/// Every prompt is played through [audio] (TapItem.promptClipId). Response
/// time, the 8 s rule and inactivity start when the prompt ends; a tap
/// while it is still playing stops it and is marked early. After the last
/// round's Next, [onFinished] is called once with the whole session.
class TapGameSession extends StatefulWidget {
  const TapGameSession({
    super.key,
    required this.plan,
    required this.text,
    required this.onFinished,
    this.audio = const NoOpPromptAudio(),
    this.clock,
  });

  final TapSessionPlan plan;
  final TapGameText text;
  final ValueChanged<TapSessionResult> onFinished;
  final PromptAudio audio;
  final MillisecondClock? clock;

  @override
  State<TapGameSession> createState() => _TapGameSessionState();
}

enum _Phase { roundIntro, trial, practiceFeedback, between, scoredIntro, stars, done }

class _TapGameSessionState extends State<TapGameSession> {
  final Stopwatch _stopwatch = Stopwatch();
  late final MillisecondClock _now;
  final List<TapTrialRecord> _records = [];

  _Phase _phase = _Phase.roundIntro;
  int _roundIndex = 0;
  int _pos = 0;

  bool _audioPlaying = false;
  int _audioEndMs = 0;
  int _audioToken = 0;
  int _inactivity = 0;
  Timer? _timer;
  Timer? _inactivityTimer;
  InstructionKey _feedback = InstructionKey.questionPracticeCorrect;
  bool _reported = false;

  // "Count and tap" only.
  final Set<String> _selected = {};
  final List<int> _tapTimes = [];
  bool _countEarly = false;

  TapRoundPlan get _round => widget.plan.rounds[_roundIndex];
  ScheduledItem get _slot => _round.schedule[_pos];
  TapItem get _item => _round.itemFor(_slot);
  TapGame get _game => _round.bank.game;
  LanguageCode get _language => widget.plan.language;

  Color get _accent => widget.plan.domain == ScreeningDomain.literacy
      ? MeekzColors.literacy
      : MeekzColors.numeracy;
  Color get _accentBackground => widget.plan.domain == ScreeningDomain.literacy
      ? MeekzColors.literacyBg
      : MeekzColors.numeracyBg;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _now = widget.clock ?? () => _stopwatch.elapsedMilliseconds;
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _announce(tapGameInstructions(_game).$2));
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
      widget.audio.play(instructionClipId(_language, key));
    }
  }

  // ── Trials ─────────────────────────────────────────────────────────────

  void _showTrial() {
    _timer?.cancel();
    _inactivityTimer?.cancel();
    final token = ++_audioToken;
    setState(() {
      _phase = _Phase.trial;
      _audioPlaying = true;
      _selected.clear();
      _tapTimes.clear();
      _countEarly = false;
    });
    widget.audio
        .play(_item.promptClipId)
        .catchError((Object _) {})
        .whenComplete(() {
      if (!mounted || token != _audioToken) {
        return;
      }
      _audioPlaying = false;
      _audioEndMs = _now();
      _startInactivity();
    });
  }

  /// Counts one inactivity period for every 10 s with no answer on a scored
  /// trial (never in practice).
  void _startInactivity() {
    _inactivityTimer?.cancel();
    if (_slot.kind == SlotKind.practice) {
      return;
    }
    _inactivityTimer = Timer.periodic(
      const Duration(milliseconds: QuestionDesign.inactivityMs),
      (_) => _inactivity++,
    );
  }

  /// Stops a prompt that is still playing (an early tap). Returns true if
  /// it was still playing.
  bool _cutPromptShort(int now) {
    if (!_audioPlaying) {
      return false;
    }
    _audioToken++; // a late "audio ended" for this trial is now ignored
    _audioPlaying = false;
    _audioEndMs = now;
    widget.audio.stop();
    return true;
  }

  void _tapTile(String id) {
    if (_phase != _Phase.trial) {
      return;
    }
    final now = _now();
    final early = _cutPromptShort(now);
    _record(id,
        responseTimeMs: early ? 0 : max(0, now - _audioEndMs), early: early);
  }

  void _skip() {
    if (_phase != _Phase.trial) {
      return;
    }
    final now = _now();
    final early = _cutPromptShort(now) || _countEarly;
    final counting = _game == TapGame.tapObjects;
    _record(
      null,
      responseTimeMs: early ? 0 : max(0, now - _audioEndMs),
      early: early,
      tapTimes: counting ? List.of(_tapTimes) : const [],
    );
  }

  /// "Count and tap": tapping an object selects it; tapping it again
  /// un-selects it. Every tap time is kept.
  void _tapObject(String id) {
    if (_phase != _Phase.trial) {
      return;
    }
    final now = _now();
    if (_cutPromptShort(now)) {
      _countEarly = true;
    }
    _tapTimes.add(max(0, now - _audioEndMs));
    setState(() {
      if (!_selected.remove(id)) {
        _selected.add(id);
      }
    });
    _startInactivity();
  }

  /// "Count and tap": the tick submits how many objects are selected. The
  /// response time is the time to the FIRST object tap (so careful counting
  /// is not a missed prompt); the time to the tick is stored separately.
  void _submitCount() {
    if (_phase != _Phase.trial) {
      return;
    }
    final now = _now();
    if (_cutPromptShort(now)) {
      _countEarly = true;
    }
    final elapsed = max(0, now - _audioEndMs);
    _record(
      '${_selected.length}',
      responseTimeMs:
          _countEarly ? 0 : (_tapTimes.isNotEmpty ? _tapTimes.first : elapsed),
      early: _countEarly,
      tapTimes: List.of(_tapTimes),
      completionTimeMs: elapsed,
    );
  }

  void _record(
    String? selected, {
    required int responseTimeMs,
    required bool early,
    List<int> tapTimes = const [],
    int? completionTimeMs,
  }) {
    _audioToken++;
    _audioPlaying = false;
    _inactivityTimer?.cancel();
    final record = TapTrialRecord(
      game: _game,
      slot: _slot,
      tapItem: _item,
      selected: selected,
      responseTimeMs: responseTimeMs,
      answeredBeforeAudioEnded: early,
      tapTimesMs: tapTimes,
      completionTimeMs: completionTimeMs,
    );
    _records.add(record);

    if (_slot.kind == SlotKind.practice) {
      final key = record.correct
          ? InstructionKey.questionPracticeCorrect
          : InstructionKey.questionPracticeTryAgain;
      setState(() {
        _phase = _Phase.practiceFeedback;
        _feedback = key;
      });
      _announce(key);
      _timer = Timer(
        const Duration(milliseconds: QuestionDesign.practiceFeedbackMs),
        _next,
      );
    } else {
      // Scored trial: no right/wrong feedback, just a short pause.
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
    if (_pos >= _round.schedule.length) {
      setState(() => _phase = _Phase.stars);
      _announce(InstructionKey.tapRoundStars);
      return;
    }
    if (wasPractice && _slot.kind != SlotKind.practice) {
      setState(() => _phase = _Phase.scoredIntro);
      _announce(InstructionKey.questionScoredIntro);
      return;
    }
    _showTrial();
  }

  void _nextRound() {
    if (_phase != _Phase.stars) {
      return;
    }
    if (_roundIndex + 1 < widget.plan.rounds.length) {
      setState(() {
        _roundIndex++;
        _pos = 0;
        _phase = _Phase.roundIntro;
      });
      _announce(tapGameInstructions(_game).$2);
      return;
    }
    setState(() => _phase = _Phase.done);
    _announce(InstructionKey.tapAllDone);
    if (_reported) {
      return;
    }
    _reported = true;
    widget.onFinished(scoreTapSession(
      trials: _records,
      inactivityCount: _inactivity,
    ));
  }

  // ── UI ─────────────────────────────────────────────────────────────────

  String _say(InstructionKey key) => instructionText(_language, key);

  @override
  Widget build(BuildContext context) {
    return switch (_phase) {
      _Phase.roundIntro => _intro(context),
      _Phase.scoredIntro => _Announcement(
          text: _say(InstructionKey.questionScoredIntro),
          button: widget.text.startButton,
          onPressed: _showTrial,
          accent: _accent,
        ),
      _Phase.stars => _stars(context),
      _Phase.done => _Announcement(
          text: _say(InstructionKey.tapAllDone),
          happy: true,
          accent: _accent,
        ),
      _Phase.trial || _Phase.practiceFeedback || _Phase.between =>
        _trialView(context),
    };
  }

  Widget _intro(BuildContext context) {
    final (title, intro) = tapGameInstructions(_game);
    return _Announcement(
      title: _say(title),
      text: _say(intro),
      button: widget.text.startButton,
      onPressed: _showTrial,
      accent: _accent,
    );
  }

  Widget _stars(BuildContext context) {
    return Center(
      key: const Key('round_stars'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MeekzBuddy(key: Key('meekz_buddy'), size: 120, happy: true),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: i == 1 ? 16 : 0),
                    child: const Icon(Icons.star_rounded,
                        size: 72, color: Color(0xFFFFB800)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _say(InstructionKey.tapRoundStars),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: MeekzColors.ink,
                  ),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: _nextRound,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(widget.text.nextButton),
            ),
          ],
        ),
      ),
    );
  }

  Widget _progress(BuildContext context) {
    final schedule = _round.schedule;
    final practice = schedule.where((s) => s.kind == SlotKind.practice).length;
    final scored = schedule.length - practice;
    final isPractice = _slot.kind == SlotKind.practice;
    final done = min(_pos - practice + 1, scored);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(MeekzRadius.sm),
          child: LinearProgressIndicator(
            value: isPractice || scored == 0 ? 0 : done / scored,
            minHeight: 10,
            backgroundColor: _accentBackground,
            valueColor: AlwaysStoppedAnimation(_accent),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            isPractice ? widget.text.practiceLabel : '$done / $scored',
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

  Widget _trialView(BuildContext context) {
    final feedback = _phase == _Phase.practiceFeedback;
    final between = _phase == _Phase.between;
    final item = _item;
    final theme = Theme.of(context).textTheme;

    final Widget bubbleText;
    if (feedback) {
      bubbleText = Text(
        _say(_feedback),
        key: const Key('tap_feedback'),
        style: theme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: _feedback == InstructionKey.questionPracticeCorrect
              ? MeekzColors.success
              : MeekzColors.primary,
        ),
      );
    } else if (between) {
      bubbleText = const SizedBox(height: 28);
    } else {
      bubbleText = Text(
        item.prompt,
        style: theme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: MeekzColors.ink,
          height: 1.3,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _progress(context),
          const SizedBox(height: 12),
          _SpeechRow(accent: _accent, child: bubbleText),
          const SizedBox(height: 4),
          const ReadAloudHint(bubble: true),
          const SizedBox(height: 8),
          if (!between && item.cardText != null) ...[
            Center(
              child: Container(
                key: const Key('word_card'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
                decoration: BoxDecoration(
                  color: MeekzColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(MeekzRadius.md),
                  border: Border.all(color: MeekzColors.ink, width: 2),
                ),
                child: Text(
                  item.cardText!,
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: MeekzColors.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Expanded(
            child: between ? const SizedBox.shrink() : _board(feedback),
          ),
          if (_game == TapGame.tapObjects && !between)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Center(
                child: SizedBox(
                  width: 120,
                  height: 64,
                  child: ElevatedButton(
                    key: const Key('tap_done'),
                    onPressed: feedback ? null : _submitCount,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MeekzColors.success,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(MeekzRadius.xl),
                      ),
                    ),
                    child: const Icon(Icons.check_rounded, size: 40),
                  ),
                ),
              ),
            ),
          TextButton(
            onPressed: feedback || between ? null : _skip,
            child: Text(widget.text.skipButton),
          ),
        ],
      ),
    );
  }

  /// The tiles, laid out to fit the space without scrolling (so every tile
  /// stays on screen): two side by side for "Which has more?", three
  /// columns for "Count and tap", two columns otherwise.
  Widget _board(bool feedback) {
    final item = _item;
    final tiles = {for (final t in item.tiles) t.id: t};
    final ids = _slot.displayedOptions;
    final (int columns, double aspect) = switch (_game) {
      TapGame.whichHasMore => (2, 1.25),
      TapGame.tapObjects => (3, 1.0),
      _ => (2, 1.0),
    };
    const gap = 14.0;
    final rows = (ids.length / columns).ceil();
    return LayoutBuilder(builder: (context, constraints) {
      final byWidth =
          (constraints.maxWidth - gap * (columns - 1)) / columns;
      final byHeight =
          (constraints.maxHeight - gap * (rows - 1)) / rows / aspect;
      final width = max(0.0, min(byWidth, byHeight));
      final size = Size(width, width * aspect);

      Widget tileFor(String id) {
        final tile = tiles[id]!;
        final counting = _game == TapGame.tapObjects;
        return TapTargetTile(
          key: ValueKey('tile_$id'),
          tile: tile,
          size: size,
          accent: _accent,
          accentBackground: _accentBackground,
          selected: counting && _selected.contains(id),
          highlight: feedback && !counting && id == item.correctAnswer,
          onTap: feedback
              ? null
              : counting
                  ? () => _tapObject(id)
                  : () => _tapTile(id),
        );
      }

      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) const SizedBox(height: gap),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var c = 0; c < columns; c++)
                  if (r * columns + c < ids.length) ...[
                    if (c > 0) const SizedBox(width: gap),
                    tileFor(ids[r * columns + c]),
                  ],
              ],
            ),
          ],
        ],
      );
    });
  }
}

/// The character with a speech bubble beside it.
class _SpeechRow extends StatelessWidget {
  const _SpeechRow({required this.accent, required this.child});

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const MeekzBuddy(key: Key('meekz_buddy'), size: 76),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: MeekzColors.surfaceContainerLowest,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(6),
                topRight: Radius.circular(MeekzRadius.lg),
                bottomLeft: Radius.circular(MeekzRadius.lg),
                bottomRight: Radius.circular(MeekzRadius.lg),
              ),
              border: Border.all(color: accent, width: 2),
            ),
            alignment: Alignment.centerLeft,
            child: child,
          ),
        ),
      ],
    );
  }
}

/// A full-screen message from the character: round introductions, "now it
/// is your turn" and the final "all done".
class _Announcement extends StatelessWidget {
  const _Announcement({
    required this.text,
    required this.accent,
    this.title,
    this.button,
    this.onPressed,
    this.happy = false,
  });

  final String? title;
  final String text;
  final String? button;
  final VoidCallback? onPressed;
  final Color accent;
  final bool happy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: MeekzBuddy(
                  key: const Key('meekz_buddy'), size: 140, happy: happy),
            ),
            const SizedBox(height: 16),
            if (title != null) ...[
              Text(
                title!,
                textAlign: TextAlign.center,
                style: theme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
              ),
              const SizedBox(height: 12),
            ],
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: MeekzColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(MeekzRadius.lg),
                border: Border.all(color: accent, width: 2),
              ),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: theme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: MeekzColors.ink,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const ReadAloudHint(),
            if (button != null) ...[
              const SizedBox(height: 28),
              ElevatedButton.icon(
                onPressed: onPressed,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(button!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
