import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';

/// Digits 1-9. Each key shows how many of that digit are still missing and
/// greys out once all nine are on the board.
class NumberPad extends StatelessWidget {
  const NumberPad({super.key, required this.controller, required this.onDigit});

  final GameController controller;
  final ValueChanged<int> onDigit;

  /// How many more of [digit] the board needs.
  ///
  /// When wrong digits are shown, only correct ones count. When they are
  /// hidden, every placed digit counts, so the pad doesn't give away which
  /// ones are wrong.
  static int remaining(GameController controller, int digit) {
    final game = controller.game;
    final placed = controller.mistakesVisible
        ? game.correctCount(digit)
        : game.placedCount(digit);
    return (9 - placed).clamp(0, 9);
  }

  @override
  Widget build(BuildContext context) {
    final larger = CalmTextScale.isLarger(context);
    // The keys have a fixed size, so they pick their own bigger text for
    // "Larger text" instead of being scaled past their boxes.
    return MediaQuery.withNoTextScaling(
      child: Row(
        children: [
          for (var d = 1; d <= 9; d++)
            Expanded(
              child: _PadKey(
                digit: d,
                remaining: remaining(controller, d),
                notesMode: controller.notesMode,
                larger: larger,
                onTap: () => onDigit(d),
              ),
            ),
        ],
      ),
    );
  }
}

class _PadKey extends StatelessWidget {
  const _PadKey({
    required this.digit,
    required this.remaining,
    required this.notesMode,
    required this.larger,
    required this.onTap,
  });

  final int digit;
  final int remaining;
  final bool notesMode;
  final bool larger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final done = remaining <= 0;
    final digitSize = (notesMode ? 24.0 : 32.0) * (larger ? 1.15 : 1);
    // In a theme with a picture behind the page (rain), each key is a
    // tile of its own, so that nothing moves behind a number.
    final tiled = CalmBackdrop.of(context).builder != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        button: true,
        enabled: !done,
        label: done ? '$digit, all placed' : '$digit, $remaining left',
        onTap: done ? null : onTap,
        excludeSemantics: true,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: done ? 0.25 : 1,
          child: Material(
            color: tiled ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: ValueKey('pad-$digit'),
              borderRadius: BorderRadius.circular(12),
              onTap: done ? null : onTap,
              child: SizedBox(
                height: larger ? 76 : 68,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      style: TextStyle(
                        fontSize: digitSize,
                        height: 1.1,
                        fontWeight: notesMode
                            ? FontWeight.w500
                            : FontWeight.w300,
                        color: done || notesMode
                            ? colors.textMuted
                            : colors.accent,
                      ),
                      child: Text('$digit'),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      done ? '' : '$remaining',
                      key: ValueKey('pad-left-$digit'),
                      style: TextStyle(
                        fontSize: larger ? 14 : 11,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
