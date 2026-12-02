import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../widgets/action_bar.dart';
import '../widgets/number_pad.dart';
import '../widgets/sudoku_board.dart';
import 'navigation.dart';
import 'settings_screen.dart';
import 'win_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  GameController get _c => widget.controller;

  /// Drives the ripple over the board when the puzzle is solved.
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _celebrating = false;
  bool _celebrationDone = false;

  /// True when the player pressed pause (as opposed to the app going to the
  /// background), so we don't auto-resume behind their back.
  bool _userPaused = false;
  bool _busy = false;
  bool _leaving = false;

  /// Why the last try for an extra life gave none (shown on the game-over
  /// panel).
  String? _extraLifeNote;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.addListener(_onChanged);
    _c.selected ??= 40;
    _c.resumeTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.removeListener(_onChanged);
    _c.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_userPaused && !_busy) _c.resumeTimer();
    } else {
      _c.pauseTimer();
    }
  }

  void _onChanged() {
    if (_c.isSolved && !_celebrating) {
      _celebrating = true;
      setState(() {});
      // People who asked their phone for less motion skip the ripple.
      final celebration = MediaQuery.disableAnimationsOf(context)
          ? Future<void>.delayed(const Duration(milliseconds: 300))
          : _wave.forward().orCancel.catchError((Object _) {});
      celebration.then((_) {
        _celebrationDone = true;
        _showResults();
      });
    } else if (_celebrationDone) {
      // The result arrived after the ripple had already finished.
      _showResults();
    }
  }

  void _showResults() {
    final outcome = _c.outcome;
    if (outcome == null || _leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => WinScreen(
          outcome: outcome,
          isDaily: _c.isDaily,
          today: _c.today ?? DateTime.now(),
        ),
        transitionsBuilder: (_, a, _, child) => fadeSlide(a, child),
      ),
    );
  }

  void _togglePause() {
    if (_c.isSolved || _c.isFailed) return;
    setState(() => _userPaused = !_userPaused);
    _userPaused ? _c.pauseTimer() : _c.resumeTimer();
  }

  Future<void> _hint() async {
    if (_c.isPaused || _c.hintTarget == null) return;
    final services = GameServices.of(context);
    final messenger = ScaffoldMessenger.of(context);
    _busy = true;
    _c.pauseTimer();
    // Uses a free hint from the streak rewards if there is one; only
    // otherwise is a video shown.
    final result = await services.earnHint(context);
    _busy = false;
    if (!mounted) return;
    _c.resumeTimer();
    final target = _c.hintTarget;
    if (result.earned) {
      if (target != null) _c.applyHint(target);
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result == RewardedAdResult.unavailable
                ? 'No video is available right now. Please try again in a '
                      'moment.'
                : 'No hint this time. The video has to play to the end.',
          ),
        ),
      );
  }

  /// Out of mistakes: watching a video gives one more mistake, once per
  /// puzzle, and the same board carries on.
  Future<void> _extraLife() async {
    // A double tap must not open two videos.
    if (_busy || !_c.canUseExtraLife) return;
    final services = GameServices.of(context);
    _busy = true;
    setState(() => _extraLifeNote = null);
    final result = await services.earnReward(context, placement: 'extra_life');
    _busy = false;
    if (!mounted) return;
    // On success the panel simply lifts and play carries on. (No pop-up
    // message: it would sit on top of the number pad.)
    if (result.earned && _c.useExtraLife()) return;
    // No reward, no life: say why, kindly, and leave the choice open.
    setState(() {
      _extraLifeNote = result == RewardedAdResult.unavailable
          ? 'No video is available right now. Check your connection and '
                'try again in a moment.'
          : 'No extra life this time. The video has to play to the end.';
    });
  }

  Future<void> _restart() async {
    setState(() => _extraLifeNote = null);
    await _c.restart();
  }

  /// Leaves this (lost) game for a fresh puzzle of the same difficulty.
  void _newGame() {
    // A double tap must not start two games.
    if (_leaving) return;
    _leaving = true;
    final services = GameServices.of(context);
    // The lost game must not save itself over the new one on its way out.
    _c.abandon();
    openGame(
      context,
      GameController.newGame(services, _c.game.puzzle.difficulty),
      replace: true,
    );
  }

  Future<void> _openSettings() async {
    _c.pauseTimer();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    if (mounted && !_userPaused) _c.resumeTimer();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final label = key.keyLabel;
    final digit = int.tryParse(label);
    if (digit != null && digit >= 1 && digit <= 9) {
      _c.input(digit);
      return KeyEventResult.handled;
    }
    final sel = _c.selected ?? 40;
    int? move;
    if (key == LogicalKeyboardKey.arrowUp && sel >= 9) move = sel - 9;
    if (key == LogicalKeyboardKey.arrowDown && sel < 72) move = sel + 9;
    if (key == LogicalKeyboardKey.arrowLeft && sel % 9 > 0) move = sel - 1;
    if (key == LogicalKeyboardKey.arrowRight && sel % 9 < 8) move = sel + 1;
    if (move != null) {
      _c.select(move);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete ||
        label == '0') {
      _c.erase();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyN) {
      _c.toggleNotesMode();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyZ || key == LogicalKeyboardKey.keyU) {
      _c.undo();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final services = GameServices.of(context);
    final puzzle = _c.game.puzzle;
    final title = puzzle.isDaily
        ? 'Daily · ${shortDate(DailyPuzzle.parseKey(puzzle.dailyKey)!)}'
        : puzzle.difficulty.label;

    return PopScope(
      // Save before the home screen refreshes its "Continue" button.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _c.pauseTimer();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: _buildScaffold(context, colors, services, title),
      ),
    );
  }

  Widget _buildScaffold(
    BuildContext context,
    CalmColors colors,
    GameServices services,
    String title,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: _userPaused ? 'Resume' : 'Pause',
            icon: Icon(
              _userPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            ),
            onPressed: _togglePause,
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            _c,
            services.settings,
            services.purchases,
            services.rewards,
          ]),
          builder: (context, _) {
            final game = _c.game;
            final failed = _c.isFailed;
            // Nothing can be played while paused, failed or celebrating.
            final playable = !_userPaused && !failed && !_c.isSolved;
            return Column(
              children: [
                // The ad has its own strip at the top, away from the number
                // pad, so it is never over the board or the controls and is
                // hard to tap by accident.
                const AdBannerSlot(placement: 'game_top'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            if (_c.mistakesVisible)
                              Flexible(
                                child: Text(
                                  game.mistakeLimit > 0
                                      ? 'Mistakes  ${game.mistakes}/'
                                            '${game.mistakesAllowed}'
                                      : 'Mistakes  ${game.mistakes}',
                                  key: const ValueKey('mistakes'),
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.fade,
                                  style: TextStyle(
                                    color: failed
                                        ? colors.error
                                        : colors.textMuted,
                                  ),
                                ),
                              ),
                            // Explains why the limit went up by one.
                            if (game.extraLivesUsed > 0 && !failed) ...[
                              const SizedBox(width: 10),
                              Icon(
                                Icons.favorite_rounded,
                                size: 13,
                                color: colors.accent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Extra life',
                                  key: const ValueKey('extra-life-badge'),
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.fade,
                                  style: TextStyle(
                                    color: colors.accent,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(
                        Icons.schedule_rounded,
                        size: 16,
                        color: colors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        formatDuration(game.elapsedSeconds),
                        style: TextStyle(
                          color: colors.textMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: SudokuBoard(
                                controller: _c,
                                onCellTap: _c.select,
                                wave: _celebrating ? _wave : null,
                              ),
                            ),
                            // Covers the whole board, so a paused game
                            // can't be studied with the clock stopped.
                            Positioned.fill(
                              child: _BoardCover(
                                visible: _userPaused,
                                child: _PausedOverlay(onResume: _togglePause),
                              ),
                            ),
                            Positioned.fill(
                              child: _BoardCover(
                                visible: failed,
                                child: _GameOverOverlay(
                                  canUseExtraLife: _c.canUseExtraLife,
                                  needsVideo: !services.purchases.adsRemoved,
                                  note: _extraLifeNote,
                                  onExtraLife: _extraLife,
                                  onRestart: _restart,
                                  // A daily puzzle has no "new game": the
                                  // next one comes tomorrow.
                                  onNewGame: _c.isDaily ? null : _newGame,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ActionBar(
                  enabled: playable,
                  notesMode: _c.notesMode,
                  canUndo: game.canUndo,
                  hintNeedsAd: !services.purchases.adsRemoved,
                  freeHints: services.rewards.hints,
                  onUndo: _c.undo,
                  onErase: _c.erase,
                  onToggleNotes: _c.toggleNotesMode,
                  onAutoNotes: _c.autoFillNotes,
                  onHint: _hint,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: IgnorePointer(
                    ignoring: !playable,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 220),
                      opacity: playable || _c.isSolved ? 1 : 0.35,
                      child: NumberPad(controller: _c, onDigit: _c.input),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Fades an opaque panel in over the board. While it is hidden it is not
/// in the widget tree at all, so it can't be tapped or read out.
class _BoardCover extends StatelessWidget {
  const _BoardCover({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: visible ? child : const SizedBox.shrink(),
    );
  }
}

class _OverlayPanel extends StatelessWidget {
  const _OverlayPanel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.boxLine, width: 2),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _PausedOverlay extends StatelessWidget {
  const _PausedOverlay({required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return _OverlayPanel(
      children: [
        Text(
          'Paused',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w300),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 160,
          child: FilledButton(onPressed: onResume, child: const Text('Resume')),
        ),
      ],
    );
  }
}

/// Shown when the mistake limit is used up.
class _GameOverOverlay extends StatelessWidget {
  const _GameOverOverlay({
    required this.canUseExtraLife,
    required this.needsVideo,
    required this.note,
    required this.onExtraLife,
    required this.onRestart,
    required this.onNewGame,
  });

  /// False once this puzzle's one extra life has been used.
  final bool canUseExtraLife;

  /// False for players who removed ads: they get the life without a video.
  final bool needsVideo;

  /// Why the last try for an extra life gave none, if it did.
  final String? note;
  final VoidCallback onExtraLife;
  final VoidCallback onRestart;

  /// Null hides the button (daily puzzles).
  final VoidCallback? onNewGame;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final muted = TextStyle(color: colors.textMuted, height: 1.4);
    // Two buttons share a row here, so they get slimmer padding and their
    // labels shrink a little rather than wrap.
    final slim = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    Widget label(String text) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false),
    );
    return _OverlayPanel(
      children: [
        Text(
          'Out of mistakes',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w300),
        ),
        const SizedBox(height: 8),
        if (canUseExtraLife) ...[
          Text(
            needsVideo
                ? 'Watch a short video to get one more mistake and carry on '
                      'with this board.'
                : 'Use your extra life to get one more mistake and carry on '
                      'with this board.',
            textAlign: TextAlign.center,
            style: muted,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('extra-life'),
            onPressed: onExtraLife,
            child: Text(
              needsVideo
                  ? 'Watch a video for an extra life'
                  : 'Use your extra life',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'One extra life per puzzle',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textMuted, fontSize: 12),
          ),
          if (note != null) ...[
            const SizedBox(height: 10),
            Text(
              note!,
              key: const ValueKey('extra-life-note'),
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.text, fontSize: 13, height: 1.35),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('restart-puzzle'),
                  style: slim,
                  onPressed: onRestart,
                  child: label('Restart puzzle'),
                ),
              ),
              if (onNewGame != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('new-game'),
                    style: slim,
                    onPressed: onNewGame,
                    child: label('New game'),
                  ),
                ),
              ],
            ],
          ),
        ] else ...[
          Text(
            // The daily puzzle has no "New game" to point at.
            onNewGame == null
                ? "You've used this puzzle's extra life. You can start it "
                      'again.'
                : "You've used this puzzle's extra life. Start it again, "
                      'or try a new one.',
            key: const ValueKey('extra-life-used'),
            textAlign: TextAlign.center,
            style: muted,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('restart-puzzle'),
            onPressed: onRestart,
            child: const Text('Restart puzzle'),
          ),
          if (onNewGame != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              key: const ValueKey('new-game'),
              onPressed: onNewGame,
              child: const Text('New game'),
            ),
          ],
        ],
      ],
    );
  }
}
