import 'package:material_ui/material_ui.dart';

import '../theme/calm_theme.dart';

/// One number on a [ResultsCard], e.g. "Time 4:05".
@immutable
class ResultStat {
  const ResultStat({
    required this.label,
    required this.value,
    this.icon,
    this.highlight = false,
  });

  final String label;
  final String value;
  final IconData? icon;

  /// Draws the value in the accent color (for the number to be proud of).
  final bool highlight;
}

/// The summary shown when a game ends: a row of numbers, with an optional
/// "new best" style badge above and a small note below.
class ResultsCard extends StatelessWidget {
  const ResultsCard({
    super.key,
    required this.stats,
    this.badge,
    this.note,
    this.footer,
  });

  final List<ResultStat> stats;

  /// Short celebration text such as "New best time". Hidden when null.
  final String? badge;

  /// Small muted line under the numbers, e.g. "Best 3:10".
  final String? note;

  /// Something extra at the bottom of the card, such as a
  /// `RewardUnlockedBanner`.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null) ...[
              ResultBadge(text: badge!),
              const SizedBox(height: 16),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final stat in stats) Expanded(child: _StatView(stat)),
              ],
            ),
            if (note != null) ...[
              const SizedBox(height: 14),
              Text(
                note!,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textMuted, fontSize: 13),
              ),
            ],
            if (footer != null) ...[
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: footer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A small rounded "New best time" pill with a star.
class ResultBadge extends StatelessWidget {
  const ResultBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: 16, color: colors.accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                color: colors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatView extends StatelessWidget {
  const _StatView(this.stat);

  final ResultStat stat;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          if (stat.icon != null) ...[
            Icon(stat.icon, size: 18, color: colors.textMuted),
            const SizedBox(height: 6),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              stat.value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w500,
                color: stat.highlight ? colors.accent : colors.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              stat.label,
              maxLines: 1,
              style: TextStyle(color: colors.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
