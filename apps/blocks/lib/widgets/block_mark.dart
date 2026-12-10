import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'block_colors.dart';

/// A small colorful mark for the home screen logo slot.
class BlockMark extends StatelessWidget {
  const BlockMark({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final palette = BlockPalette.ofTheme(colors);
    final cell = size / 4.2;
    final gap = cell * 0.12;
    Widget brick(int color, {double? w, double? h}) => Container(
      width: w ?? cell,
      height: h ?? cell,
      decoration: BoxDecoration(
        color: palette.of(color),
        borderRadius: BorderRadius.circular(cell * 0.22),
        boxShadow: [
          BoxShadow(
            color: palette.of(color).withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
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
              color: colors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: colors.boxLine, width: 2),
            ),
          ),
          // A playful T-shaped cluster.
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
