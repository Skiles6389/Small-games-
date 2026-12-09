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

  /// What the game-over panel says when the mistake limit is used up.
  static const _gameOverTexts = GameOverTexts(
    title: 'Out of mistakes',
    offerWithVideo:
        'Watch a short video to get one more mistake and carry on '
        'with this board.',
    offerWithoutVideo:
        'Use your extra life to get one more mistake and carry on '
        'with this board.',
    limit: 'One extra life per puzzle',
    used:
        "You've used this puzzle's extra life. Start it again, "
        'or try a new one.',
    // The daily puzzle has no "New game" to point at.
    usedNoNewGame:
        "You've used this puzzle's extra life. You can start it "
        'again.',
    restart: 'Restart puzzle',
  );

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

  /// True after the player taps a cell this visit. Auto notes needs a real
  /// pick so it does not fill the silent default center cell's box.
  bool _userPickedCell = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.addListener(_onChanged);
    _c.selected ??= 40;
    _c.resumeTimer();
  }

  void _selectCell(int index) {
    _userPickedCell = true;
    _c.select(index);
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
      calmPageRoute<void>(
        duration: const Duration(milliseconds: 450),
        // Nothing ever goes back to a finished game.
        reverseDuration: const Duration(milliseconds: 300),
        builder: (_) => WinScreen(
          outcome: outcome,
          isDaily: _c.isDaily,
          today: _c.today ?? DateTime.now(),
        ),
      ),
    );
  }

  void _togglePause() {
    if (_c.isSolved || _c.isFailed) return;
    setState(() => _userPaused = !_userPaused);
    _userPaused ? _c.pauseTimer() : _c.resumeTimer();
  }

  Future<void> _hint() async {
    if (_busy || _c.isPaused || _c.hintTarget == null) return;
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
    _showHintDenied(messenger, result);
  }

  /// One-shot auto-notes for the selected cell's 3×3 box: confirm, then
  /// spend the same hint budget as Hint.
  Future<void> _autoNotes() async {
    if (_busy || _c.isPaused || _c.isSolved || _c.isFailed) return;
    final messenger = ScaffoldMessenger.of(context);
    if (!_userPickedCell || _c.selected == null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Select a cell first.')));
      return;
    }
    if (!_c.canAutoFillNotes) return;
    final services = GameServices.of(context);
    _busy = true;
    _c.pauseTimer();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fill notes for this box?'),
        content: const Text('Uses 1 hint.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('auto-notes-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Fill notes'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      _busy = false;
      _c.resumeTimer();
      return;
    }
    // Same free-hint bank / rewarded-ad path as the Hint button.
    final result = await services.earnHint(context);
    _busy = false;
    if (!mounted) return;
    _c.resumeTimer();
    if (result.earned) {
      _c.autoFillNotes();
      return;
    }
    _showHintDenied(messenger, result);
  }

  void _showHintDenied(
    ScaffoldMessengerState messenger,
    RewardedAdResult result,
  ) {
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
    setState(() => _extraLifeNote = extraLifeRefusal(result));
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
    return CalmScaffold(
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
                      ElapsedTimeLabel(
                        text: formatDuration(game.elapsedSeconds),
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
                                onCellTap: _selectCell,
                                wave: _celebrating ? _wave : null,
                              ),
                            ),
                            // Covers the whole board, so a paused game
                            // can't be studied with the clock stopped.
                            Positioned.fill(
                              child: BoardCover(
                                visible: _userPaused,
                                child: PausedOverlay(onResume: _togglePause),
                              ),
                            ),
                            Positioned.fill(
                              child: BoardCover(
                                visible: failed,
                                child: GameOverPanel(
                                  texts: _gameOverTexts,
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
                  onAutoNotes: _autoNotes,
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
