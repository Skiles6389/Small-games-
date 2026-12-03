import 'package:material_ui/material_ui.dart';

import '../theme/calm_theme.dart';

/// One round button with a label under it, for a row of game controls
/// (undo, notes, hint, flag mode...). It fills an equal share of the row.
class RoundActionButton extends StatelessWidget {
  const RoundActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.active = false,
    this.badge,
    this.tooltip,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// False dims the button and stops it reacting.
  final bool enabled;

  /// True draws it in the accent color (a mode that is switched on).
  final bool active;

  /// A small tag on the corner (see [ActionBadge]).
  final Widget? badge;
  final String? tooltip;

  /// What a screen reader says instead of the tooltip, badge and label
  /// read one after another (e.g. "Buoy mode, on").
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final fg = active ? colors.accent : colors.text;
    final button = Opacity(
      opacity: enabled ? 1 : 0.35,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: active
                          ? colors.accent.withValues(alpha: 0.16)
                          : colors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: fg, size: 22),
                  ),
                  if (badge != null)
                    Positioned(right: -8, top: -4, child: badge!),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(fontSize: 12, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final withTooltip = tooltip == null
        ? button
        : Tooltip(message: tooltip!, child: button);
    return Expanded(
      child: semanticLabel == null
          ? withTooltip
          : Semantics(
              label: semanticLabel,
              button: true,
              enabled: enabled,
              onTap: enabled ? onTap : null,
              excludeSemantics: true,
              child: withTooltip,
            ),
    );
  }
}

/// The small tag on a [RoundActionButton]: "ON", "AD", "3 FREE".
class ActionBadge extends StatelessWidget {
  const ActionBadge({super.key, required this.text, required this.filled});

  final String text;

  /// True for the accent-colored version.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: filled ? colors.accent : colors.surfaceHigh,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: filled ? colors.background : colors.textMuted,
        ),
      ),
    );
  }

  /// The tag for a hint button: nothing for players who removed ads, the
  /// number of free hints if there are any, otherwise "AD".
  static Widget? forHint({required bool needsAd, required int freeHints}) =>
      !needsAd
      ? null
      : freeHints > 0
      ? ActionBadge(text: '$freeHints FREE', filled: true)
      : const ActionBadge(text: 'AD', filled: false);
}
