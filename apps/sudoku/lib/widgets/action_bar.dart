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
    return Row(
      children: [
        RoundActionButton(
          key: const ValueKey('action-undo'),
          icon: Icons.undo_rounded,
          label: 'Undo',
          enabled: enabled && canUndo,
          onTap: onUndo,
        ),
        RoundActionButton(
          key: const ValueKey('action-erase'),
          icon: Icons.backspace_outlined,
          label: 'Erase',
          enabled: enabled,
          onTap: onErase,
        ),
        RoundActionButton(
          key: const ValueKey('action-notes'),
          icon: Icons.edit_outlined,
          label: 'Notes',
          enabled: enabled,
          active: notesMode,
          badge: ActionBadge(text: notesMode ? 'ON' : 'OFF', filled: notesMode),
          onTap: onToggleNotes,
        ),
        RoundActionButton(
          key: const ValueKey('action-auto-notes'),
          icon: Icons.auto_fix_high_rounded,
          label: 'Auto notes',
          tooltip: 'Fill in every possible note (free)',
          enabled: enabled,
          onTap: onAutoNotes,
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
      ],
    );
  }
}
