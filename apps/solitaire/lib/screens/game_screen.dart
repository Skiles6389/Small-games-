import 'dart:async';
import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/card.dart';
import '../game/game_controller.dart';
import '../theme/vintage_casino.dart';
import '../widgets/klondike_table.dart';
import '../widgets/playing_card_view.dart';
import 'settings_screen.dart';
import 'win_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  GameController get _c => widget.controller;

  bool _userPaused = false;
  bool _busy = false;
  bool _leaving = false;
  bool _cascadeDone = false;
  bool _offeredAutoComplete = false;
  late final AnimationController _cascade;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cascade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _c.addListener(_onChanged);
    _c.resumeTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.removeListener(_onChanged);
    _cascade.dispose();
    _c.dispose();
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
    if (_c.isWon && !_cascadeDone) {
      _startCascade();
      return;
    }
    if (_c.game.canAutoComplete && !_offeredAutoComplete && !_c.isWon) {
      _offeredAutoComplete = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _offerAutoComplete();
      });
    }
    if (mounted) setState(() {});
  }

  Future<void> _startCascade() async {
    _cascadeDone = true;
    _c.pauseTimer();
    setState(() {});
    final reduce = MediaQuery.disableAnimationsOf(context) ||
        GameServices.of(context).settings.reduceMotion;
    if (!reduce) {
      await _cascade.forward().orCancel.catchError((Object _) {});
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!mounted || _leaving) return;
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

  Future<void> _offerAutoComplete() async {
    if (!mounted || _c.isWon) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Auto-complete?'),
        content: const Text(
          'Every card is face up. Finish the foundations automatically?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          TextButton(
            key: const ValueKey('auto-complete-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Complete'),
          ),
        ],
      ),
    );
    if (go == true && mounted) {
      _c.autoCompleteStep();
    }
  }

  void _togglePause() {
    if (_c.isWon) return;
    setState(() => _userPaused = !_userPaused);
    _userPaused ? _c.pauseTimer() : _c.resumeTimer();
  }

  Future<void> _hint() async {
    if (_busy || _c.isPaused || _c.isWon) return;
    final move = _c.hintTarget;
    if (move == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('No useful move right now.')));
      return;
    }
    final services = GameServices.of(context);
    final messenger = ScaffoldMessenger.of(context);
    _busy = true;
    _c.pauseTimer();
    final result = await services.earnHint(context);
    _busy = false;
    if (!mounted) return;
    if (!_userPaused) _c.resumeTimer();
    if (result.earned) {
      _c.applyHint(move);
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

  Future<void> _openSettings() async {
    _c.pauseTimer();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    if (mounted && !_userPaused) _c.resumeTimer();
  }

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final title = _c.isDaily
        ? 'Daily Deal · ${shortDate(DailyPuzzle.parseKey(_c.game.dailyKey)!)}'
        : _c.game.drawMode.label;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _c.pauseTimer();
      },
      child: CalmScaffold(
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
              icon: const Icon(Icons.settings_outlined),
              onPressed: _openSettings,
            ),
          ],
        ),
        body: Column(
          children: [
            _StatusBar(controller: _c),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = ((constraints.maxWidth - 48) / 7)
                      .clamp(40.0, 64.0);
                  return Stack(
                    children: [
                      KlondikeTable(controller: _c, cardWidth: cardWidth),
                      if (_userPaused || _c.isPaused)
                        _PauseOverlay(onResume: _togglePause),
                      if (_cascade.isAnimating || _cascade.isCompleted)
                        _CascadeOverlay(
                          animation: _cascade,
                          cardWidth: cardWidth,
                        ),
                    ],
                  );
                },
              ),
            ),
            _ActionBar(
              canUndo: _c.canUndo && !_c.isWon,
              hintNeedsAd:
                  !services.purchases.adsRemoved && services.rewards.hints <= 0,
              freeHints: services.rewards.hints,
              enabled: !_userPaused && !_c.isWon,
              onUndo: _c.undo,
              onHint: _hint,
              onAutoComplete: _c.game.canAutoComplete && !_c.isWon
                  ? () => _c.autoCompleteStep()
                  : null,
            ),
            const AdBannerSlot(placement: 'game_bottom'),
          ],
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final g = controller.game;
    final muted = CalmColors.of(context).textMuted;
    TextStyle style() => VintageCasino.body(fontSize: 13, color: muted).copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          Text('Score ${g.score}', style: style()),
          const Spacer(),
          Text('Moves ${g.moves}', style: style()),
          const Spacer(),
          Text(formatDuration(g.seconds), style: style()),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.canUndo,
    required this.hintNeedsAd,
    required this.freeHints,
    required this.enabled,
    required this.onUndo,
    required this.onHint,
    this.onAutoComplete,
  });

  final bool canUndo;
  final bool hintNeedsAd;
  final int freeHints;
  final bool enabled;
  final VoidCallback onUndo;
  final VoidCallback onHint;
  final VoidCallback? onAutoComplete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        children: [
          RoundActionButton(
            key: const ValueKey('action-undo'),
            icon: Icons.undo_rounded,
            label: 'Undo',
            enabled: enabled && canUndo,
            onTap: onUndo,
          ),
          RoundActionButton(
            key: const ValueKey('action-hint'),
            icon: Icons.lightbulb_outline_rounded,
            label: 'Hint',
            enabled: enabled,
            badge: ActionBadge.forHint(
              needsAd: hintNeedsAd,
              freeHints: freeHints,
            ),
            onTap: onHint,
          ),
          if (onAutoComplete != null)
            RoundActionButton(
              key: const ValueKey('action-autocomplete'),
              icon: Icons.auto_awesome_rounded,
              label: 'Finish',
              enabled: enabled,
              onTap: onAutoComplete!,
            ),
        ],
      ),
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: FilledButton(
            onPressed: onResume,
            style: FilledButton.styleFrom(
              backgroundColor: VintageCasino.gold,
              foregroundColor: VintageCasino.feltDeep,
            ),
            child: const Text('Resume'),
          ),
        ),
      ),
    );
  }
}

/// Cascading foundation cards for the win celebration.
class _CascadeOverlay extends StatelessWidget {
  const _CascadeOverlay({required this.animation, required this.cardWidth});

  final Animation<double> animation;
  final double cardWidth;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        final size = MediaQuery.sizeOf(context);
        final cards = <Widget>[];
        final rng = math.Random(7);
        for (var i = 0; i < 24; i++) {
          final suit = Suit.values[i % 4];
          final rank = Rank(1 + (i % 13));
          final card = PlayingCard(suit, rank, faceUp: true);
          final startX = (i % 4) * (size.width / 4) + 20;
          final dx = (rng.nextDouble() - 0.5) * size.width * 0.6;
          final dy = size.height * (0.2 + rng.nextDouble() * 0.7);
          final x = startX + dx * t;
          final y = -80 + dy * Curves.easeIn.transform(t);
          final rot = (rng.nextDouble() - 0.5) * 2.2 * t;
          cards.add(
            Positioned(
              left: x,
              top: y,
              child: Transform.rotate(
                angle: rot,
                child: PlayingCardView(card: card, width: cardWidth * 0.9),
              ),
            ),
          );
        }
        return IgnorePointer(
          child: Stack(children: cards),
        );
      },
    );
  }
}
