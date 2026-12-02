import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import 'navigation.dart';

/// The celebration after a solved puzzle: a check mark, drifting confetti
/// and a card with the result.
class WinScreen extends StatefulWidget {
  const WinScreen({
    super.key,
    required this.outcome,
    required this.isDaily,
    required this.today,
  });

  final GameOutcome outcome;
  final bool isDaily;

  /// The date the game was played on (opens the right calendar month).
  final DateTime today;

  @override
  State<WinScreen> createState() => _WinScreenState();
}

class _WinScreenState extends State<WinScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) GameServices.of(context).onGameFinished();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // People who asked their phone for less motion get the result at once.
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.value = 1;
    } else {
      _anim.forward();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  bool _leavingForAd = false;

  /// Leaving the results is the natural break between games, so this is
  /// where the occasional full-screen ad goes (never over the celebration
  /// and never in the middle of a puzzle). [go] runs once it is closed, or
  /// straight away if no ad is due.
  Future<void> _leave(VoidCallback go) async {
    if (_leavingForAd) return;
    _leavingForAd = true;
    await GameServices.of(context).showInterstitialIfDue(context);
    _leavingForAd = false;
    if (mounted) go();
  }

  /// Replaces this screen, so "back" from the rewards goes home (where the
  /// streak counter shows the new day).
  void _openRewards() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => StreakRewardsScreen(today: widget.today),
      ),
    );
  }

  Animation<double> _interval(double begin, double end, [Curve? curve]) =>
      CurvedAnimation(
        parent: _anim,
        curve: Interval(begin, end, curve: curve ?? Curves.easeOutCubic),
      );

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final o = widget.outcome;
    final services = GameServices.of(context);
    final notes = [
      if (!o.isNewBest && o.previousBestSeconds != null)
        'Your best: ${formatDuration(o.previousBestSeconds!)}',
      if (o.streakFreezeUsed) 'A streak freeze covered the day you missed.',
    ];

    final details = FadeTransition(
      opacity: _interval(0.35, 0.8),
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(_interval(0.35, 0.8)),
        child: Column(
          children: [
            Text(
              widget.isDaily ? 'Daily puzzle solved' : 'Solved!',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w300),
            ),
            const SizedBox(height: 6),
            Text(
              widget.isDaily
                  ? 'See you tomorrow'
                  : '${o.difficulty.label} puzzle',
              style: TextStyle(color: colors.textMuted),
            ),
            const SizedBox(height: 24),
            ResultsCard(
              badge: o.isNewBest ? 'New best time' : null,
              note: notes.isEmpty ? null : notes.join('\n'),
              // The claim moment for a streak reward.
              footer: o.rewards.isEmpty
                  ? null
                  : RewardUnlockedBanner(
                      rewards: o.rewards,
                      onTap: _openRewards,
                    ),
              stats: [
                ResultStat(
                  label: 'Time',
                  value: formatDuration(o.seconds),
                  highlight: o.isNewBest,
                ),
                ResultStat(label: 'Mistakes', value: '${o.mistakes}'),
                ResultStat(label: 'Hints', value: '${o.hintsUsed}'),
                if (o.dailyStreak != null)
                  ResultStat(
                    label: 'Day streak',
                    value: '${o.dailyStreak}',
                    highlight: true,
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    final buttons = FadeTransition(
      opacity: _interval(0.6, 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: () => _leave(
              () => openGame(
                context,
                GameController.newGame(services, o.difficulty),
                replace: true,
              ),
            ),
            child: Text('New ${o.difficulty.label} game'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (widget.isDaily) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _openRewards,
                    child: const Text('Streak rewards'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _leave(() => Navigator.of(context).pop()),
                  child: const Text('Home'),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              // Scrolls instead of overflowing on short screens or with
              // larger text.
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Spacer(flex: 3),
                          Center(child: _Badge(animation: _anim)),
                          const SizedBox(height: 24),
                          details,
                          const Spacer(flex: 3),
                          const SizedBox(height: 24),
                          buttons,
                          const Spacer(),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Positioned.fill(child: CalmConfetti()),
        ],
      ),
    );
  }
}

/// A check mark that pops in, surrounded by a soft ring of dots.
class _Badge extends StatelessWidget {
  const _Badge({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final pop = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.45, curve: Curves.easeOutBack),
    );
    final ring = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.1, 0.9, curve: Curves.easeOutCubic),
    );
    return SizedBox(
      width: 180,
      height: 180,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(180, 180),
              painter: _RingPainter(ring.value, colors.accent),
            ),
            Transform.scale(
              scale: pop.value,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.accent.withValues(alpha: 0.16),
                  border: Border.all(color: colors.accent, width: 2),
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 52,
                  color: colors.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final center = size.center(Offset.zero);
    final radius = 52 + 34 * t;
    final paint = Paint()..color = color.withValues(alpha: (1 - t) * 0.8 + 0.1);
    for (var k = 0; k < 12; k++) {
      final angle = k * math.pi / 6;
      final offset = Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawCircle(center + offset, 3.5 * (1 - t * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.color != color;
}
