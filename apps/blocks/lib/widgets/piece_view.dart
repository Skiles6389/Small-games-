import 'package:material_ui/material_ui.dart';

import '../engine/piece.dart';
import 'block_colors.dart';
import 'jelly_brick.dart';

/// Draws a [BlockPiece] as a cluster of jelly bricks.
class PieceView extends StatelessWidget {
  const PieceView({
    super.key,
    required this.piece,
    required this.cellSize,
    required this.palette,
    this.opacity = 1,
    this.ghost = false,
    this.depth = 1.05,
  });

  final BlockPiece piece;
  final double cellSize;
  final BlockPalette palette;
  final double opacity;
  final bool ghost;
  final double depth;

  @override
  Widget build(BuildContext context) {
    final gap = cellSize * 0.06;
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
                child: JellyBrick(
                  color: color,
                  opacity: ghost ? 0.38 : 1,
                  depth: ghost ? 0.35 : depth,
                  showHighlight: !ghost,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
