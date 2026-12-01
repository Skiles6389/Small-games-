import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// Undo / Erase / Notes / Auto notes / Hint buttons above the number pad.
class ActionBar extends StatelessWidget {
  const ActionBar({
    super.key,
    required this.notesMode,
    required this.canUndo,
    required this.hintNeedsAd,
    this.freeHints = 0,
    required this.onUndo,
    required this.onErase,
    required this.onToggleNotes,
    required this.onAutoNotes,
    required this.onHint,
    this.enabled = true,
  });

  final bool notesMode;
  final bool canUndo;
  final bool hintNeedsAd;

  /// Free hints earned from the daily streak. They are used before an ad.
  final int freeHints;
  final VoidCallback onUndo;
  final VoidCallback onErase;
  final VoidCallback onToggleNotes;

  /// Fills in every possible pencil mark (free).
  final VoidCallback onAutoNotes;
  final VoidCallback onHint;

  /// False while the game is paused or over: every button is dimmed.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Row(
      children: [
        _ActionButton(
          key: const ValueKey('action-undo'),
          icon: Icons.undo_rounded,
          label: 'Undo',
          enabled: enabled && canUndo,
          onTap: onUndo,
        ),
        _ActionButton(
          key: const ValueKey('action-erase'),
          icon: Icons.backspace_outlined,
          label: 'Erase',
          enabled: enabled,
          onTap: onErase,
        ),
        _ActionButton(
          key: const ValueKey('action-notes'),
          icon: Icons.edit_outlined,
          label: 'Notes',
          enabled: enabled,
          active: notesMode,
          badge: _Badge(
            text: notesMode ? 'ON' : 'OFF',
            filled: notesMode,
            colors: colors,
          ),
          onTap: onToggleNotes,
        ),
        _ActionButton(
          key: const ValueKey('action-auto-notes'),
          icon: Icons.auto_fix_high_rounded,
          label: 'Auto notes',
          tooltip: 'Fill in every possible note (free)',
          enabled: enabled,
          onTap: onAutoNotes,
        ),
        _ActionButton(
          key: const ValueKey('action-hint'),
          icon: Icons.lightbulb_outline_rounded,
          label: 'Hint',
          enabled: enabled,
          badge: !hintNeedsAd
              ? null
              : freeHints > 0
              ? _Badge(text: '$freeHints FREE', filled: true, colors: colors)
              : _Badge(text: 'AD', filled: false, colors: colors),
          onTap: onHint,
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.active = false,
    this.badge,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool active;
  final Widget? badge;
  final String? tooltip;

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
    return Expanded(
      child: tooltip == null
          ? button
          : Tooltip(message: tooltip!, child: button),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.text,
    required this.filled,
    required this.colors,
  });

  final String text;
  final bool filled;
  final CalmColors colors;

  @override
  Widget build(BuildContext context) {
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
}
