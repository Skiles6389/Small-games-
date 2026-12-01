import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../services/game_services.dart';
import '../theme/calm_theme.dart';
import '../util/format.dart';

/// A soft flame in a round halo: the mark of a daily streak. It is drawn in
/// the theme's accent color rather than fiery orange, to stay calm.
class StreakFlame extends StatelessWidget {
  const StreakFlame({
    super.key,
    this.size = 52,
    this.lit = true,
    this.pulse = 0,
    this.ring = 0,
  });

  final double size;

  /// False while there is no streak: the flame is greyed out.
  final bool lit;

  /// 0-1: how far the flame is swollen (used when the streak grows).
  final double pulse;

  /// 0-1: progress of a ring that spreads out from the halo and fades.
  final double ring;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final color = lit ? colors.accent : colors.textMuted;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (ring > 0 && ring < 1)
            Transform.scale(
              // Stays small enough to fit inside a card's padding.
              scale: 1 + 0.26 * Curves.easeOut.transform(ring),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.7 * (1 - ring)),
                    width: 2,
                  ),
                ),
                child: SizedBox.square(dimension: size),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: lit ? 0.14 + 0.10 * pulse : 0.08),
            ),
            child: SizedBox.square(dimension: size),
          ),
          Transform.scale(
            scale: 1 + 0.28 * pulse,
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  lit ? Color.lerp(colors.accent, colors.text, 0.55)! : color,
                  color,
                ],
              ).createShader(bounds),
              child: Icon(
                Icons.local_fire_department_rounded,
                size: size * 0.58,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The streak shown big on a home screen: a flame, "7 day streak", and how
/// far the next reward is. When the streak has grown since it was last on
/// screen (the player just won the daily puzzle), the number counts up and
/// the flame swells once.
///
/// Reads the streak and rewards from [GameServices].
class StreakCounter extends StatefulWidget {
  const StreakCounter({super.key, required this.today, this.onTap});

  /// "Now" (passed in so tests and the rest of the screen agree on it).
  final DateTime today;

  /// Usually opens the rewards screen.
  final VoidCallback? onTap;

  @override
  State<StreakCounter> createState() => _StreakCounterState();
}

class _StreakCounterState extends State<StreakCounter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _celebration = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  /// The number on screen once any animation has finished.
  int? _shown;

  /// The number the running (or about to run) animation counts up from.
  int? _from;

  /// True for the one frame between noticing a longer streak and starting
  /// the animation.
  bool _starting = false;

  /// Counts animations, so a finished one can tell if it is still current.
  int _run = 0;

  @override
  void dispose() {
    _celebration.dispose();
    super.dispose();
  }

  /// Decides which number to show for the real streak [actual].
  void _reconcile(int actual, {required bool visible, required bool still}) {
    final shown = _shown;
    if (shown == null || actual < shown || (still && actual != shown)) {
      _shown = actual;
      _from = null;
      return;
    }
    // Wait until this screen is the one being looked at, so the player
    // actually sees their streak grow.
    if (actual == shown || !visible || _starting) return;
    _from = _from ?? shown;
    _shown = actual;
    _starting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _starting = false;
      final run = ++_run;
      _celebration.forward(from: 0).whenCompleteOrCancel(() {
        if (mounted && run == _run) setState(() => _from = null);
      });
    });
  }

  static double _phase(double t, double begin, double end) =>
      ((t - begin) / (end - begin)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    final still = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        services.streak,
        services.rewards,
        _celebration,
      ]),
      builder: (context, _) {
        final streak = services.streak;
        _reconcile(
          streak.currentStreak(widget.today),
          visible: visible,
          still: still,
        );
        final shown = _shown!;
        final from = _from;
        // 0 before the animation starts, 1 when there is none.
        final t = from == null ? 1.0 : (_starting ? 0.0 : _celebration.value);

        // The old number leaves, then the new one arrives.
        final leaving = t < 0.42;
        final number = leaving ? (from ?? shown) : shown;
        final out = Curves.easeIn.transform(_phase(t, 0.22, 0.42));
        final arrive = Curves.easeOutBack.transform(_phase(t, 0.42, 0.66));
        final offset = leaving ? -14 * out : 14 * (1 - arrive);
        final opacity = leaving ? 1 - out : _phase(t, 0.42, 0.56);
        final pulse = t >= 1 ? 0.0 : math.sin(_phase(t, 0.3, 0.85) * math.pi);

        final plan = services.rewards.plan;
        final next = plan.nextMilestoneDay(shown);
        final previous = plan.previousMilestoneDay(shown);
        final String status;
        if (shown == 0) {
          status = 'Solve the daily puzzle to start a streak';
        } else if (streak.freezeReady(widget.today)) {
          status = 'Freeze ready · solve today to keep your streak';
        } else if (next == null) {
          status = 'Every reward earned';
        } else {
          final reward = services.rewards
              .rewardsAt(next)
              .map((r) => r.title)
              .join(' + ');
          status = '${dayCount(next - shown)} to go · $reward';
        }

        return _CounterCard(
          onTap: widget.onTap,
          flame: StreakFlame(
            lit: shown > 0,
            pulse: pulse,
            ring: _phase(t, 0.34, 1),
          ),
          number: Transform.translate(
            offset: Offset(0, offset),
            child: Opacity(
              opacity: opacity,
              child: Text('$number', key: const ValueKey('streak-count')),
            ),
          ),
          lit: shown > 0,
          hasBadge: services.rewards.earnedBadges.isNotEmpty,
          progress: next == null
              ? 1
              : (shown - previous) / math.max(1, next - previous),
          status: status,
          semanticsLabel:
              '$shown day streak. $status. Opens your streak rewards.',
        );
      },
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({
    required this.flame,
    required this.number,
    required this.lit,
    required this.hasBadge,
    required this.progress,
    required this.status,
    required this.semanticsLabel,
    this.onTap,
  });

  final Widget flame;
  final Widget number;
  final bool lit;
  final bool hasBadge;
  final double progress;
  final String status;
  final String semanticsLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticsLabel,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  flame,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            DefaultTextStyle.merge(
                              style: TextStyle(
                                fontSize: 30,
                                height: 1,
                                fontWeight: FontWeight.w600,
                                color: lit ? colors.accent : colors.textMuted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              child: number,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'day streak',
                                maxLines: 1,
                                overflow: TextOverflow.fade,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: lit ? colors.text : colors.textMuted,
                                ),
                              ),
                            ),
                            if (hasBadge) ...[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.workspace_premium_rounded,
                                size: 18,
                                color: colors.accent,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: progress.clamp(0.0, 1.0),
                            minHeight: 5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          status,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, color: colors.textMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
