import 'package:material_ui/material_ui.dart';

import '../engine/piece.dart';
import 'block_colors.dart';

/// Draws a [BlockPiece] as a grid of rounded bricks.
class PieceView extends StatelessWidget {
  const PieceView({
    super.key,
    required this.piece,
    required this.cellSize,
    required this.palette,
    this.opacity = 1,
    this.ghost = false,
  });

  final BlockPiece piece;
  final double cellSize;
  final BlockPalette palette;
  final double opacity;
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    final gap = cellSize * 0.08;
    final brick = cellSize - gap;
    final color = palette.of(piece.colorIndex);
    return SizedBox(
      width: piece.width * cellSize,
      height: piece.height * cellSize,
      child: Opacity(
        opacity: opacity,
        child: Stack(
          children: [
            for (final c in piece.cells)
              Positioned(
                left: c.col * cellSize + gap / 2,
                top: c.row * cellSize + gap / 2,
                width: brick,
                height: brick,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ghost ? color.withValues(alpha: 0.35) : color,
                    borderRadius: BorderRadius.circular(brick * 0.22),
                    border: ghost
                        ? Border.all(
                            color: color.withValues(alpha: 0.85),
                            width: 1.5,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
