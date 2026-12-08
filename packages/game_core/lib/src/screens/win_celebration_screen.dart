import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../rewards/reward_banner.dart';
import '../rewards/streak_rewards.dart';
import '../rewards/streak_rewards_screen.dart';
import '../services/game_services.dart';
import '../theme/calm_theme.dart';
import '../widgets/calm_confetti.dart';
import '../widgets/results_card.dart';
import '../widgets/calm_scaffold.dart';

/// The celebration after a win: a badge that pops in, drifting confetti, a
/// card with the result, and buttons for what to do next.
///
/// It also does the bookkeeping that belongs to the end of a game: it
/// counts the finished game towards the occasional full-screen ad, and
/// shows that ad (if one is due) when the player leaves, never over the
/// celebration itself.
class WinCelebrationScreen extends StatefulWidget {
  const WinCelebrationScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.stats,
    required this.primaryLabel,
    required this.onPrimary,
    required this.isDaily,
    required this.today,
    this.badge,
    this.note,
    this.rewards = const [],
    this.icon = Icons.check_rounded,
    this.picture,
  });

  /// "Solved!"
  final String title;

  /// "Easy puzzle"
  final String subtitle;

  /// The numbers on the results card (time, mistakes, streak...).
  final List<ResultStat> stats;

  /// The main button, e.g. "New Easy game".
  final String primaryLabel;

  /// Runs when the main button is pressed, after any ad has been closed.
  /// It should replace this screen (for example with a new game).
  final void Function(BuildContext context) onPrimary;

  /// Daily games get a "Streak rewards" button.
  final bool isDaily;

  /// The date the game was played on (opens the right calendar month).
  final DateTime today;

  /// A small tag on the card, e.g. "New best time".
  final String? badge;

  /// A line of small print under the numbers.
  final String? note;

  /// Streak rewards this win unlocked (usually none).
  final List<GrantedReward> rewards;

  /// The picture in the badge.
  final IconData icon;

  /// A picture of the game's own to show instead of the badge.
  final Widget? picture;

  @override
  State<WinCelebrationScreen> createState() => _WinCelebrationScreenState();
}

class _WinCelebrationScreenState extends State<WinCelebrationScreen>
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
  /// and never in the middle of a game). [go] runs once it is closed, or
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
              widget.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w300),
            ),
            const SizedBox(height: 6),
            Text(
              widget.subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textMuted),
            ),
            const SizedBox(height: 24),
            ResultsCard(
              badge: widget.badge,
              note: widget.note,
              // The claim moment for a streak reward.
              footer: widget.rewards.isEmpty
                  ? null
                  : RewardUnlockedBanner(
                      rewards: widget.rewards,
                      onTap: _openRewards,
                    ),
              stats: widget.stats,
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
            onPressed: () => _leave(() => widget.onPrimary(context)),
            child: Text(widget.primaryLabel),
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

    return CalmScaffold(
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
                          Center(
                            child: widget.picture != null
                                // It grows into place rather than fading
                                // in: a fade would have to blend the whole
                                // (possibly moving) picture on every frame.
                                ? ScaleTransition(
                                    scale: Tween(begin: 0.92, end: 1.0).animate(
                                      _interval(0, 0.5, Curves.easeOutCubic),
                                    ),
                                    child: widget.picture,
                                  )
                                : _Badge(animation: _anim, icon: widget.icon),
                          ),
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

/// An icon that pops in, surrounded by a soft ring of dots.
class _Badge extends StatelessWidget {
  const _Badge({required this.animation, required this.icon});

  final Animation<double> animation;
  final IconData icon;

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
                child: Icon(icon, size: 52, color: colors.accent),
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
