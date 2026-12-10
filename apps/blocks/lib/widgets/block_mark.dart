import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/neon_arcade.dart';
import 'block_colors.dart';
import 'jelly_brick.dart';

/// A small neon jelly mark for the home screen logo slot.
class BlockMark extends StatelessWidget {
  const BlockMark({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final palette = BlockPalette.ofTheme(colors);
    final cell = size / 4.2;
    final gap = cell * 0.1;
    Widget brick(int color) => SizedBox(
      width: cell,
      height: cell,
      child: JellyBrick(color: palette.of(color), depth: 1.25),
    );

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.92,
            height: size * 0.92,
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: NeonArcade.hotPink, width: 2),
              boxShadow: [
                BoxShadow(
                  color: NeonArcade.hotPink.withValues(alpha: 0.4),
                  blurRadius: 16,
                ),
                BoxShadow(
                  color: NeonArcade.violet.withValues(alpha: 0.25),
                  blurRadius: 24,
                ),
              ],
            ),
          ),
          // A playful T-shaped jelly cluster.
          Positioned(
            top: size * 0.22,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                brick(0),
                SizedBox(width: gap),
                brick(3),
                SizedBox(width: gap),
                brick(2),
              ],
            ),
          ),
          Positioned(
            top: size * 0.22 + cell + gap,
            child: brick(5),
          ),
          Positioned(
            top: size * 0.22 + 2 * (cell + gap),
            child: brick(4),
          ),
        ],
      ),
    );
  }
}
