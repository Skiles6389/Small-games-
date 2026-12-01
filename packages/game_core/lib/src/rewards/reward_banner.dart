import 'package:material_ui/material_ui.dart';

import '../theme/calm_theme.dart';
import 'streak_rewards.dart';

/// The "Reward unlocked!" moment: a highlighted panel listing what the
/// player just earned. Made for the bottom of a `ResultsCard`. It pops in
/// shortly after it appears.
class RewardUnlockedBanner extends StatefulWidget {
  const RewardUnlockedBanner({
    super.key,
    required this.rewards,
    this.title = 'Reward unlocked!',
    this.delay = const Duration(milliseconds: 900),
    this.onTap,
  });

  final List<GrantedReward> rewards;
  final String title;

  /// How long to wait before popping in (lets the results appear first).
  final Duration delay;

  /// Usually opens the rewards screen.
  final VoidCallback? onTap;

  @override
  State<RewardUnlockedBanner> createState() => _RewardUnlockedBannerState();
}

class _RewardUnlockedBannerState extends State<RewardUnlockedBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: widget.delay + const Duration(milliseconds: 550),
  );
  late final double _begin =
      widget.delay.inMilliseconds / _pop.duration!.inMilliseconds;
  late final CurvedAnimation _fade = CurvedAnimation(
    parent: _pop,
    curve: Interval(_begin, 1),
  );
  late final CurvedAnimation _scale = CurvedAnimation(
    parent: _pop,
    curve: Interval(_begin, 1, curve: Curves.easeOutBack),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pop.value = 1;
    } else {
      _pop.forward();
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    _scale.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.rewards.isEmpty) return const SizedBox.shrink();
    final colors = CalmColors.of(context);
    final day = widget.rewards.first.day;
    final panel = Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.accent.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.accent.withValues(alpha: 0.18),
            ),
            child: Icon(
              widget.rewards.length == 1
                  ? widget.rewards.first.reward.icon
                  : Icons.card_giftcard_rounded,
              size: 22,
              color: colors.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    color: colors.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.rewards.map((g) => g.reward.title).join(' + '),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.rewards.length == 1
                      ? 'Day $day streak · '
                            '${widget.rewards.first.reward.description}'
                      : 'For your $day-day streak.',
                  style: TextStyle(color: colors.textMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (widget.onTap != null)
            Icon(Icons.chevron_right_rounded, color: colors.textMuted),
        ],
      ),
    );
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: Tween(begin: 0.85, end: 1.0).animate(_scale),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('reward-banner'),
            borderRadius: BorderRadius.circular(14),
            onTap: widget.onTap,
            child: panel,
          ),
        ),
      ),
    );
  }
}
