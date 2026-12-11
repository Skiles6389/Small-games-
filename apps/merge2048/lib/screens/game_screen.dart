import 'dart:async';

import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../branding.dart';
import '../engine/direction.dart';
import '../engine/tile.dart';
import '../game/game_controller.dart';
import '../theme/gem_merge.dart';
import '../widgets/gem_tile.dart';
import '../widgets/merge_board_view.dart';
import 'navigation.dart';
import 'settings_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  GameController get _c => widget.controller;

  static const _slideDuration = Duration(milliseconds: 140);
  static const _popDuration = Duration(milliseconds: 220);

  static const _gameOverTexts = GameOverTexts(
    title: 'No moves left',
    offerWithVideo:
        'Watch a short video for one more undo, then keep sliding.',
    offerWithoutVideo: 'Use an undo to take back the last swipe.',
    limit: 'One free undo per game; more via video',
    used: "You're out of moves. Try again, or start a new board.",
    usedNoNewGame: "You're out of moves on today's board.",
    restart: 'Play again',
    newGame: 'New game',
    videoButton: 'Watch a video to undo',
    freeButton: 'Undo last move',
  );

  late final AnimationController _slideAnim;
  late final AnimationController _popAnim;
  MoveResult? _lastMove;
  bool _busy = false;
  bool _leaving = false;
  bool _showGameOver = false;
  bool _showWin = false;
  String? _continueNote;
  int _lastEventSerial = 0;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _slideAnim = AnimationController(vsync: this, duration: _slideDuration)
      ..addListener(() {
        if (mounted) setState(() {});
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _popAnim.forward(from: 0);
        }
      });
    _popAnim = AnimationController(vsync: this, duration: _popDuration)
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _c.addListener(_onChanged);
    _showGameOver = _c.isGameOver;
    _showWin = _c.showWinPrompt;
  }

  @override
  void dispose() {
    _slideAnim.dispose();
    _popAnim.dispose();
    _focus.dispose();
    _c.removeListener(_onChanged);
    _c.dispose();
    super.dispose();
  }

  void _onChanged() {
    final event = _c.lastEvent;
    if (event != null && event.serial != _lastEventSerial) {
      _lastEventSerial = event.serial;
      if (event.move != null &&
          (event.kind == BoardEventKind.moved ||
              event.kind == BoardEventKind.merged ||
              event.kind == BoardEventKind.won ||
              event.kind == BoardEventKind.gameOver)) {
        _playMove(event.move!);
      }
      if (event.kind == BoardEventKind.won) {
        Future<void>.delayed(_slideDuration + _popDuration, () {
          if (mounted && _c.showWinPrompt) setState(() => _showWin = true);
        });
      }
      if (event.kind == BoardEventKind.gameOver) {
        Future<void>.delayed(_slideDuration + _popDuration, () {
          if (mounted && _c.isGameOver) setState(() => _showGameOver = true);
        });
      }
      if (event.kind == BoardEventKind.keepGoing) {
        setState(() => _showWin = false);
      }
      if (event.kind == BoardEventKind.undone ||
          event.kind == BoardEventKind.restarted) {
        setState(() {
          _showGameOver = _c.isGameOver;
          _showWin = _c.showWinPrompt;
          _lastMove = null;
        });
      }
    }
    if (mounted) setState(() {});
  }

  void _playMove(MoveResult move) {
    final reduce = GameServices.of(context).settings.reduceMotion;
    setState(() => _lastMove = move);
    if (reduce) {
      _slideAnim.value = 1;
      _popAnim.value = 1;
      return;
    }
    _popAnim.value = 0;
    _slideAnim.forward(from: 0);
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  void _swipe(Direction direction) {
    if (_busy || _showGameOver || _showWin) return;
    _c.swipe(direction);
  }

  Future<void> _undo() async {
    if (_busy || _showWin) return;
    if (_c.game.canUndoFree) {
      _c.undoFree();
      return;
    }
    if (!_c.game.canUndoWithReward) return;
    final services = GameServices.of(context);
    _busy = true;
    setState(() => _continueNote = null);
    final result = await services.earnReward(context, placement: 'undo');
    _busy = false;
    if (!mounted) return;
    if (result.earned && _c.undoAfterReward()) {
      setState(() => _showGameOver = false);
      return;
    }
    setState(() => _continueNote = extraLifeRefusal(result));
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_continueNote!)));
    }
  }

  Future<void> _continueFromGameOver() async {
    if (_busy || !_c.game.canUndoWithReward) return;
    final services = GameServices.of(context);
    final needsVideo = !services.purchases.adsRemoved;
    if (!needsVideo || _c.game.canUndoFree) {
      if (_c.game.canUndoFree) {
        _c.undoFree();
      } else {
        _c.undoAfterReward();
      }
      setState(() => _showGameOver = false);
      return;
    }
    _busy = true;
    setState(() => _continueNote = null);
    final result = await services.earnReward(context, placement: 'undo');
    _busy = false;
    if (!mounted) return;
    if (result.earned && _c.undoAfterReward()) {
      setState(() => _showGameOver = false);
      return;
    }
    setState(() => _continueNote = extraLifeRefusal(result));
  }

  Future<void> _leaveFinished(void Function() next) async {
    if (_busy || _leaving) return;
    _busy = true;
    await _c.finalizeGameOver();
    if (!mounted) {
      _busy = false;
      return;
    }
    final services = GameServices.of(context);
    services.onGameFinished();
    await services.showInterstitialIfDue(context);
    _busy = false;
    if (mounted) next();
  }

  void _playAgain() => _leaveFinished(() {
        setState(() {
          _continueNote = null;
          _showGameOver = false;
          _showWin = false;
        });
        _c.restart();
      });

  void _newGame() => _leaveFinished(() {
        _leaving = true;
        final services = GameServices.of(context);
        _c.abandon();
        openGame(
          context,
          GameController.newGame(services, size: _c.game.size),
          replace: true,
        );
      });

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    Direction? dir;
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      dir = Direction.up;
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.keyS) {
      dir = Direction.down;
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.keyA) {
      dir = Direction.left;
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      dir = Direction.right;
    } else if (key == LogicalKeyboardKey.keyZ || key == LogicalKeyboardKey.keyU) {
      unawaited(_undo());
      return KeyEventResult.handled;
    }
    if (dir != null) {
      _swipe(dir);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final title = _c.isDaily
        ? 'Daily · ${shortDate(DailyPuzzle.parseKey(_c.game.dailyKey)!)}'
        : gameTitle;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_c.save());
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              IconButton(
                tooltip: _c.game.canUndoFree
                    ? 'Undo (1 free left)'
                    : 'Undo (watch a video)',
                icon: const Icon(Icons.undo_rounded),
                onPressed: _c.game.canUndoWithReward && !_showWin ? _undo : null,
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
        _c.highScores,
      ]),
      builder: (context, _) {
        final game = _c.game;
        final colors = CalmColors.of(context);
        final playable = !game.isGameOver && !game.showWinPrompt;
        final best = _c.highScores.bestFor(game.size);

        return SafeArea(
          top: false,
          child: Column(
            children: [
              const AdBannerSlot(placement: 'game_top'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: _ScoreChip(
                        label: 'Score',
                        value: '${game.score}',
                        emphasize: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ScoreChip(
                        label: 'Best',
                        value: '${best > game.score ? best : game.score}',
                      ),
                    ),
                    const SizedBox(width: 10),
                    _ScoreChip(
                      label: 'Top',
                      value: '${game.bestTile}',
                      accent: true,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topCenter,
                        child: MergeBoardView(
                          controller: _c,
                          playable: playable,
                          slideProgress: _slideAnim.value,
                          popProgress: _popAnim.value,
                          lastMove: _lastMove,
                          onSwipe: _swipe,
                        ),
                      ),
                      BoardCover(
                        visible: _showWin && game.showWinPrompt,
                        child: _WinOverlay(
                          onKeepGoing: () {
                            _c.keepGoing();
                            setState(() => _showWin = false);
                          },
                          onNewGame: _c.isDaily ? null : _newGameFromWin,
                        ),
                      ),
                      BoardCover(
                        visible: _showGameOver && game.isGameOver,
                        child: _ResultsOverlay(
                          texts: _gameOverTexts,
                          score: game.score,
                          best: _c.outcome?.bestScore ?? best,
                          isNewBest: _c.outcome?.isNewBest ?? false,
                          bestTile: game.bestTile,
                          canUndo: game.canUndoWithReward,
                          needsVideo: !services.purchases.adsRemoved &&
                              !game.canUndoFree,
                          note: _continueNote,
                          onUndo: _continueFromGameOver,
                          onPlayAgain: _playAgain,
                          onNewGame: _c.isDaily ? null : _newGame,
                          colors: colors,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _newGameFromWin() {
    if (_leaving) return;
    _leaving = true;
    final services = GameServices.of(context);
    _c.abandon();
    openGame(
      context,
      GameController.newGame(services, size: _c.game.size),
      replace: true,
    );
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool emphasize;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final valueColor = accent
        ? GemMerge.gold
        : (emphasize ? GemMerge.goldSoft : colors.text);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: GemMerge.gold.withValues(alpha: accent || emphasize ? 0.75 : 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.4,
              color: colors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: GemMerge.display(
              fontSize: emphasize ? 24 : 20,
              color: valueColor,
              letterSpacing: 0.8,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

class _WinOverlay extends StatelessWidget {
  const _WinOverlay({required this.onKeepGoing, required this.onNewGame});

  final VoidCallback onKeepGoing;
  final VoidCallback? onNewGame;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return OverlayPanel(
      picture: const GemTile(value: 2048, size: 72),
      children: [
        Text(
          'You made 2048!',
          textAlign: TextAlign.center,
          style: GemMerge.display(
            fontSize: 26,
            color: GemMerge.gold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'A diamond on the board. Keep going for a higher score?',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.textMuted, height: 1.4),
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('keep-going'),
          onPressed: onKeepGoing,
          child: const Text('Keep going'),
        ),
        if (onNewGame != null) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: onNewGame,
            child: const Text('New game'),
          ),
        ],
      ],
    );
  }
}

class _ResultsOverlay extends StatelessWidget {
  const _ResultsOverlay({
    required this.texts,
    required this.score,
    required this.best,
    required this.isNewBest,
    required this.bestTile,
    required this.canUndo,
    required this.needsVideo,
    required this.note,
    required this.onUndo,
    required this.onPlayAgain,
    required this.onNewGame,
    required this.colors,
  });

  final GameOverTexts texts;
  final int score;
  final int best;
  final bool isNewBest;
  final int bestTile;
  final bool canUndo;
  final bool needsVideo;
  final String? note;
  final VoidCallback onUndo;
  final VoidCallback onPlayAgain;
  final VoidCallback? onNewGame;
  final CalmColors colors;

  @override
  Widget build(BuildContext context) {
    return OverlayPanel(
      children: [
        Text(
          texts.title,
          textAlign: TextAlign.center,
          style: GemMerge.display(
            fontSize: 24,
            color: GemMerge.gold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 14),
        ResultsCard(
          badge: isNewBest ? 'New best score' : null,
          stats: [
            ResultStat(label: 'Score', value: '$score', highlight: isNewBest),
            ResultStat(label: 'Best', value: '$best'),
            ResultStat(label: 'Top gem', value: '$bestTile'),
          ],
        ),
        const SizedBox(height: 16),
        if (canUndo) ...[
          Text(
            needsVideo ? texts.offerWithVideo : texts.offerWithoutVideo,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textMuted, height: 1.4),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey('extra-life'),
            onPressed: onUndo,
            child: Text(
              needsVideo ? texts.videoButton : texts.freeButton,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            texts.limit,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textMuted, fontSize: 12),
          ),
          if (note != null) ...[
            const SizedBox(height: 10),
            Text(
              note!,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.text, fontSize: 13, height: 1.35),
            ),
          ],
          const SizedBox(height: 12),
        ],
        FilledButton(
          key: const ValueKey('restart-puzzle'),
          onPressed: onPlayAgain,
          child: Text(texts.restart),
        ),
        if (onNewGame != null) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            key: const ValueKey('new-game'),
            onPressed: onNewGame,
            child: Text(texts.newGame),
          ),
        ],
      ],
    );
  }
}
