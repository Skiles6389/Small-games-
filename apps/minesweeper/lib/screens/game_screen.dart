import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../game/mine_game.dart';
import '../scenery/scenery_backdrop.dart';
import '../widgets/minefield_view.dart';
import '../widgets/naval_art.dart';
import '../widgets/naval_chrome.dart';
import 'navigation.dart';
import 'settings_screen.dart';
import 'win_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  GameController get _c => widget.controller;

  /// What the game-over panel says after a mine went off.
  static const _gameOverTexts = GameOverTexts(
    title: 'The ship is lost',
    offerWithVideo:
        'Watch a short video to repair the ship and carry on with this '
        'board. The mine you hit gets a buoy.',
    offerWithoutVideo:
        'Use your extra life to repair the ship and carry on with this '
        'board. The mine you hit gets a buoy.',
    limit: 'One extra life per board',
    used:
        "You've used this board's extra life. Try it again, or start a "
        'new one.',
    // The daily board has no "New game" to point at.
    usedNoNewGame: "You've used this board's extra life. You can try it again.",
    restart: 'Try again',
  );

  /// True when the player pressed pause (as opposed to the app going to the
  /// background), so we don't auto-resume behind their back.
  bool _userPaused = false;
  bool _busy = false;
  bool _leaving = false;

  /// The game-over panel waits for the explosions to play out. A game
  /// that was already lost when it was opened shows it straight away.
  bool _showGameOver = false;

  /// True once the all-clear sweep after a win has finished.
  bool _allClearDone = false;

  /// Why the last try for an extra life gave none (shown on the game-over
  /// panel).
  String? _extraLifeNote;

  /// What the view button (whole sea / back to the ship) does right now.
  final SeaViewControls _view = SeaViewControls();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.addListener(_onChanged);
    _showGameOver = _c.isLost;
    _c.resumeTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.removeListener(_onChanged);
    _c.dispose();
    _view.dispose();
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
    // The result can arrive after the all-clear sweep has finished.
    if (_c.isWon && _allClearDone) _showResults();
  }

  void _onBlastDone() {
    if (mounted && _c.isLost) setState(() => _showGameOver = true);
  }

  void _onAllClearDone() {
    _allClearDone = true;
    _showResults();
  }

  void _showResults() {
    final outcome = _c.outcome;
    if (outcome == null || _leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pushReplacement(
      calmPageRoute<void>(
        duration: const Duration(milliseconds: 450),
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
    if (_c.game.isOver) return;
    setState(() => _userPaused = !_userPaused);
    _userPaused ? _c.pauseTimer() : _c.resumeTimer();
  }

  /// A sonar scan clears one safe tile. It uses a free hint from the streak
  /// rewards if there is one; only otherwise is a video shown.
  Future<void> _hint() async {
    if (_busy || _c.isPaused || _c.hintTarget == null) return;
    final services = GameServices.of(context);
    final messenger = ScaffoldMessenger.of(context);
    _busy = true;
    _c.pauseTimer();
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
                : 'No sonar scan this time. The video has to play to the '
                      'end.',
          ),
        ),
      );
  }

  /// The ship is lost: watching a video repairs it, once per board, and
  /// the same board carries on with the mine marked.
  Future<void> _extraLife() async {
    // A double tap must not open two videos.
    if (_busy || !_c.canUseExtraLife) return;
    final services = GameServices.of(context);
    _busy = true;
    setState(() => _extraLifeNote = null);
    final result = await services.earnReward(context, placement: 'extra_life');
    _busy = false;
    if (!mounted) return;
    if (result.earned && _c.useExtraLife()) {
      // The panel lifts and play carries on.
      setState(() => _showGameOver = false);
      return;
    }
    // No reward, no life: say why, kindly, and leave the choice open.
    setState(() => _extraLifeNote = extraLifeRefusal(result));
  }

  /// A lost game counts as a finished one, and moving on from it is a
  /// natural break: the place for the occasional full-screen ad. [next]
  /// runs once that is closed (or straight away if none is due).
  Future<void> _leaveLostGame(void Function() next) async {
    // A double tap must not start two games.
    if (_busy || _leaving) return;
    _busy = true;
    final services = GameServices.of(context);
    services.onGameFinished();
    await services.showInterstitialIfDue(context);
    _busy = false;
    if (mounted) next();
  }

  /// Starts the same board again.
  void _restart() => _leaveLostGame(() {
    setState(() {
      _extraLifeNote = null;
      _showGameOver = false;
    });
    _c.restart();
  });

  /// Leaves this (lost) game for a fresh board of the same size.
  void _newGame() => _leaveLostGame(() {
    _leaving = true;
    final services = GameServices.of(context);
    // The lost game must not save itself over the new one on its way out.
    _c.abandon();
    openGame(
      context,
      GameController.newGame(services, _c.game.board.difficulty),
      replace: true,
    );
  });

  Future<void> _openSettings() async {
    _c.pauseTimer();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    if (mounted && !_userPaused) _c.resumeTimer();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyF || key == LogicalKeyboardKey.keyB) {
      if (!_c.isPaused) _c.setFlagMode(!_c.flagMode);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyP) {
      _togglePause();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// One line under the board: the aim of the game, or what is going on.
  String _goalLine() {
    final game = _c.game;
    if (game.isWon) return 'All clear. The ship is safe.';
    if (game.isLost) return 'A mine went off, and the whole field with it.';
    if (_c.outOfBuoysNudge) {
      return 'All ${game.mineCount} buoys are out. Lift one to move it.';
    }
    if (_c.flagMode) {
      return 'Buoy mode: tap deep water to drop or lift a buoy.';
    }
    return 'Mark every mine with a buoy so the ship is safe from the blast.';
  }

  @override
  Widget build(BuildContext context) {
    final board = _c.game.board;
    final title = board.isDaily
        ? 'Daily · ${shortDate(DailyPuzzle.parseKey(board.dailyKey)!)}'
        : board.difficulty.label;

    return PopScope(
      // Save before the home screen refreshes its "Continue" button.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _c.pauseTimer();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          appBar: AppBar(
            // The top bar is a strip of hull plate, with the title
            // stencilled on it.
            flexibleSpace: CustomPaint(
              painter: HullPlatePainter(
                NavalPalette.of(CalmColors.of(context)),
                squareTop: true,
              ),
            ),
            title: StencilText(
              title,
              size: 18,
              letterSpacing: 2.5,
              cutColor: NavalPalette.of(CalmColors.of(context)).plate,
            ),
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
          body: _buildBody(context),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final services = GameServices.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        _c,
        services.settings,
        services.purchases,
        services.rewards,
      ]),
      builder: (context, _) {
        final game = _c.game;
        // Nothing can be played while paused or once the game is over.
        final playable = !_userPaused && !game.isOver;
        // Around the board lie the islands: a different group for every
        // board, and the same for everyone who plays that board.
        return SceneryBackdrop(
          seed: islandSeed(game.board),
          moving: !_c.isPaused && !game.isOver,
          child: SafeArea(top: false, child: _layout(context, game, playable)),
        );
      },
    );
  }

  /// The screen from top to bottom. Each part is marked for the islands
  /// to keep clear of ([SceneryKeepClear]); they fill what is left over.
  Widget _layout(BuildContext context, MineGame game, bool playable) {
    final colors = CalmColors.of(context);
    final services = GameServices.of(context);
    final lost = _c.isLost;
    final flags = game.flagCount;
    return Column(
      children: [
        // The ad has its own strip at the top, away from the controls,
        // so it is never over the board and is hard to tap by accident.
        const SceneryKeepClear(child: AdBannerSlot(placement: 'game_top')),
        SceneryKeepClear(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: HullPlate(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    // Read out as one sentence.
                    child: Semantics(
                      container: true,
                      label:
                          'Mines marked: $flags of ${game.mineCount}'
                          '${game.extraLivesUsed > 0 && !lost ? '. Ship repaired' : ''}',
                      excludeSemantics: true,
                      child: Row(
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                children: [
                                  StencilText(
                                    'Mines marked',
                                    size: 11.5,
                                    color: colors.textMuted,
                                    letterSpacing: 1.6,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '$flags / ${game.mineCount}',
                                    key: const ValueKey('mines-marked'),
                                    maxLines: 1,
                                    softWrap: false,
                                    style: TextStyle(
                                      fontSize: 19,
                                      height: 1.2,
                                      fontWeight: FontWeight.w700,
                                      color: lost || flags > game.mineCount
                                          ? colors.error
                                          : game.isWon
                                          ? colors.accent
                                          : colors.text,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // A spanner shows that the ship has been
                          // repaired (the one extra life is used).
                          if (game.extraLivesUsed > 0 && !lost) ...[
                            const SizedBox(width: 10),
                            Icon(
                              Icons.build_rounded,
                              key: const ValueKey('extra-life-badge'),
                              size: 15,
                              color: colors.accent,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElapsedTimeLabel(text: formatDuration(game.elapsedSeconds)),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: MinefieldView(
              controller: _c,
              controls: _view,
              onBlastDone: _onBlastDone,
              onAllClearDone: _onAllClearDone,
              overlays: [
                // Covers the whole board, so a paused game can't be
                // studied with the clock stopped.
                BoardCover(
                  visible: _userPaused,
                  child: PausedOverlay(onResume: _togglePause),
                ),
                BoardCover(
                  visible: lost && _showGameOver,
                  child: GameOverPanel(
                    texts: _gameOverTexts,
                    // The wreck, lying on her side of the panel.
                    illustration: DecoratedBox(
                      decoration: BoxDecoration(
                        color: NavalPalette.of(colors).shallowWater,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 9,
                        ),
                        child: RotatedBox(
                          quarterTurns: 1,
                          child: ShipPicture(width: 30, damage: 1),
                        ),
                      ),
                    ),
                    canUseExtraLife: _c.canUseExtraLife,
                    needsVideo: !services.purchases.adsRemoved,
                    note: _extraLifeNote,
                    onExtraLife: _extraLife,
                    onRestart: _restart,
                    // A daily board has no "new game": the next one
                    // comes tomorrow.
                    onNewGame: _c.isDaily ? null : _newGame,
                  ),
                ),
              ],
            ),
          ),
        ),
        SceneryKeepClear(
          child: SizedBox(
            height: 44,
            // A sea that can be zoomed has a small button at the end of
            // this line: the whole sea, or back to the ship. (Down here
            // it can never cover a cell.)
            child: ListenableBuilder(
              listenable: _view,
              builder: (context, line) {
                final action = _view.action;
                if (action == null) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: line,
                  );
                }
                return Row(
                  children: [
                    // (As wide as the button, to keep the line centered.)
                    const SizedBox(width: SeaViewButton.width + 12),
                    Expanded(child: line!),
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: SeaViewButton(
                        action: action,
                        enabled: playable,
                        onTap: _view.press,
                      ),
                    ),
                  ],
                );
              },
              child: Center(
                child: Text(
                  _goalLine(),
                  key: const ValueKey('goal-line'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.25,
                    // (A little lighter than muted text elsewhere: it is
                    // read against the sea, not the page.)
                    color: _c.outOfBuoysNudge && playable
                        ? colors.text
                        : Color.lerp(colors.textMuted, colors.text, 0.4),
                  ),
                ),
              ),
            ),
          ),
        ),
        SceneryKeepClear(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                NavalButton(
                  key: const ValueKey('mode-sweep'),
                  icon: Icons.waves_rounded,
                  label: 'Sweep',
                  tooltip: 'Taps sweep the water',
                  semanticLabel: _c.flagMode
                      ? 'Sweep mode, off'
                      : 'Sweep mode, on',
                  enabled: playable,
                  active: !_c.flagMode,
                  onTap: () => _c.setFlagMode(false),
                ),
                NavalButton(
                  key: const ValueKey('mode-buoy'),
                  icon: Icons.flag_rounded,
                  label: 'Buoy',
                  tooltip: 'Taps drop or lift a buoy',
                  semanticLabel: _c.flagMode
                      ? 'Buoy mode, on'
                      : 'Buoy mode, off',
                  enabled: playable,
                  active: _c.flagMode,
                  lamp: _c.flagMode,
                  onTap: () => _c.setFlagMode(!_c.flagMode),
                ),
                NavalButton(
                  key: const ValueKey('action-hint'),
                  icon: Icons.radar_rounded,
                  label: 'Sonar',
                  tooltip: 'Clears one safe tile',
                  semanticLabel: services.purchases.adsRemoved
                      ? 'Sonar scan: clears one safe tile'
                      : services.rewards.hints > 0
                      ? 'Sonar scan: clears one safe tile. '
                            '${services.rewards.hints} free'
                      : 'Sonar scan: clears one safe tile. Plays a video',
                  enabled: playable,
                  // Free for players who removed ads; otherwise a free
                  // scan from the streak if there is one, or a video.
                  tag: services.purchases.adsRemoved
                      ? null
                      : services.rewards.hints > 0
                      ? '${services.rewards.hints} FREE'
                      : 'AD',
                  onTap: _hint,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
