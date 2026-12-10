import 'dart:async';

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../branding.dart';
import '../engine/board.dart';
import '../game/game_controller.dart';
import '../theme/neon_arcade.dart';
import '../widgets/block_board_view.dart';
import 'navigation.dart';
import 'settings_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with TickerProviderStateMixin {
  GameController get _c => widget.controller;

  static const _gameOverTexts = GameOverTexts(
    title: 'No moves left',
    offerWithVideo:
        'Watch a short video to clear some blocks and keep going with '
        'this board.',
    offerWithoutVideo:
        'Use your continue to clear some blocks and keep going with '
        'this board.',
    limit: 'One continue per game',
    used:
        "You've used this game's continue. Try again, or start a new one.",
    usedNoNewGame: "You've used this game's continue.",
    restart: 'Play again',
    newGame: 'New game',
    videoButton: 'Watch a video to continue',
    freeButton: 'Continue',
  );

  static const _clearDuration = Duration(milliseconds: 520);
  static const _landDuration = Duration(milliseconds: 420);

  bool _busy = false;
  bool _leaving = false;
  bool _showGameOver = false;
  String? _continueNote;
  Set<int> _clearingCells = {};
  Map<int, int> _clearingColors = {};
  Set<int> _landingCells = {};
  late final AnimationController _clearAnim;
  Timer? _landTimer;
  int _lastEventSerial = 0;

  @override
  void initState() {
    super.initState();
    _clearAnim = AnimationController(vsync: this, duration: _clearDuration)
      ..addListener(() {
        if (mounted) setState(() {});
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _clearingCells = {};
            _clearingColors = {};
          });
        }
      });
    _c.addListener(_onChanged);
    _showGameOver = _c.isGameOver;
  }

  @override
  void dispose() {
    _landTimer?.cancel();
    _clearAnim.dispose();
    _c.removeListener(_onChanged);
    _c.dispose();
    super.dispose();
  }

  void _onChanged() {
    final event = _c.lastEvent;
    if (event != null && event.serial != _lastEventSerial) {
      _lastEventSerial = event.serial;
      if (event.placement != null &&
          (event.kind == BoardEventKind.cleared ||
              event.kind == BoardEventKind.placed ||
              event.kind == BoardEventKind.gameOver)) {
        _playPlacementMotion(event.placement!);
      }
      if (event.kind == BoardEventKind.cleared && event.placement != null) {
        _playClear(event.placement!);
      }
      if (event.kind == BoardEventKind.gameOver) {
        // Let a clear animation finish first when both happen together.
        Future<void>.delayed(_clearDuration, () {
          if (mounted && _c.isGameOver) setState(() => _showGameOver = true);
        });
      }
    }
    if (mounted) setState(() {});
  }

  void _playPlacementMotion(PlacementResult placement) {
    final cleared = {
      for (final c in placement.clearedCells)
        c.row * BlockBoard.size + c.col,
    };
    final landing = {
      for (final c in placement.filled)
        c.row * BlockBoard.size + c.col,
    }..removeAll(cleared);
    _landTimer?.cancel();
    setState(() => _landingCells = landing);
    _landTimer = Timer(_landDuration, () {
      if (mounted) setState(() => _landingCells = {});
    });
  }

  void _playClear(PlacementResult placement) {
    final cells = <int>{};
    final colors = <int, int>{};
    for (var i = 0; i < placement.clearedCells.length; i++) {
      final c = placement.clearedCells[i];
      final index = c.row * BlockBoard.size + c.col;
      cells.add(index);
      colors[index] = i < placement.clearedColors.length
          ? placement.clearedColors[i]
          : placement.piece.colorIndex;
    }
    setState(() {
      _clearingCells = cells;
      _clearingColors = colors;
    });
    _clearAnim.forward(from: 0);
  }

  Future<void> _openSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
  }

  Future<void> _continueWithReward() async {
    if (_busy || !_c.canContinue) return;
    final services = GameServices.of(context);
    _busy = true;
    setState(() => _continueNote = null);
    final result = await services.earnReward(context, placement: 'continue');
    _busy = false;
    if (!mounted) return;
    if (result.earned && _c.useContinue()) {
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
    });
    _c.restart();
  });

  void _newGame() => _leaveFinished(() {
    _leaving = true;
    final services = GameServices.of(context);
    _c.abandon();
    openGame(
      context,
      GameController.newGame(services),
      replace: true,
    );
  });

  @override
  Widget build(BuildContext context) {
    final title = _c.isDaily
        ? 'Daily · ${shortDate(DailyPuzzle.parseKey(_c.game.dailyKey)!)}'
        : gameTitle;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_c.save());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.tune_rounded),
              onPressed: _openSettings,
            ),
          ],
        ),
        body: _buildBody(context),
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
        final playable = !game.isGameOver;
        final best = _c.highScores.bestFor(isDaily: _c.isDaily);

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
                    if (game.combo > 0) ...[
                      const SizedBox(width: 10),
                      _ScoreChip(
                        label: 'Combo',
                        value: '×${game.combo}',
                        accent: true,
                      ),
                    ],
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
                        child: BlockBoardView(
                          controller: _c,
                          playable: playable,
                          clearingCells: _clearingCells,
                          clearingColors: _clearingColors,
                          landingCells: _landingCells,
                          clearProgress: _clearAnim.value,
                        ),
                      ),
                      BoardCover(
                        visible: _showGameOver && game.isGameOver,
                        child: _ResultsOverlay(
                          texts: _gameOverTexts,
                          score: game.score,
                          best: _c.outcome?.bestScore ?? best,
                          isNewBest: _c.outcome?.isNewBest ?? false,
                          canContinue: _c.canContinue,
                          needsVideo: !services.purchases.adsRemoved,
                          note: _continueNote,
                          onContinue: _continueWithReward,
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
    final neon = accent || emphasize;
    final valueColor = accent
        ? NeonArcade.cyan
        : (emphasize ? NeonArcade.hotPink : colors.text);
    return Transform(
      transform: Matrix4.skewX(-0.08),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: neon
                ? NeonArcade.hotPink.withValues(alpha: 0.9)
                : NeonArcade.violet.withValues(alpha: 0.65),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: (neon ? NeonArcade.hotPink : NeonArcade.violet)
                  .withValues(alpha: 0.35),
              blurRadius: 10,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: NeonArcade.display(
                fontSize: 10,
                weight: FontWeight.w600,
                color: colors.textMuted,
                letterSpacing: 1.6,
                shadows: const [],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: NeonArcade.display(
                fontSize: emphasize ? 22 : 18,
                color: valueColor,
                letterSpacing: 1.2,
              ).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Game-over card: score, best, continue offer, play again.
class _ResultsOverlay extends StatelessWidget {
  const _ResultsOverlay({
    required this.texts,
    required this.score,
    required this.best,
    required this.isNewBest,
    required this.canContinue,
    required this.needsVideo,
    required this.note,
    required this.onContinue,
    required this.onPlayAgain,
    required this.onNewGame,
    required this.colors,
  });

  final GameOverTexts texts;
  final int score;
  final int best;
  final bool isNewBest;
  final bool canContinue;
  final bool needsVideo;
  final String? note;
  final VoidCallback onContinue;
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
          style: NeonArcade.display(
            fontSize: 24,
            color: NeonArcade.hotPink,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 14),
        ResultsCard(
          badge: isNewBest ? 'New best score' : null,
          stats: [
            ResultStat(
              label: 'Score',
              value: '$score',
              highlight: isNewBest,
            ),
            ResultStat(label: 'Best', value: '$best'),
          ],
        ),
        const SizedBox(height: 16),
        if (canContinue) ...[
          Text(
            needsVideo ? texts.offerWithVideo : texts.offerWithoutVideo,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textMuted, height: 1.4),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey('extra-life'),
            onPressed: onContinue,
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
