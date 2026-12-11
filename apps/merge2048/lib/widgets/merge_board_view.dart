import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/direction.dart';
import '../engine/tile.dart';
import '../game/game_controller.dart';
import '../theme/gem_merge.dart';
import 'gem_tile.dart';

/// Jewelry-box board with sliding / popping gem tiles.
class MergeBoardView extends StatefulWidget {
  const MergeBoardView({
    super.key,
    required this.controller,
    required this.playable,
    required this.slideProgress,
    required this.popProgress,
    required this.lastMove,
    required this.onSwipe,
  });

  final GameController controller;
  final bool playable;
  final double slideProgress;
  final double popProgress;
  final MoveResult? lastMove;
  final ValueChanged<Direction> onSwipe;

  @override
  State<MergeBoardView> createState() => _MergeBoardViewState();
}

class _MergeBoardViewState extends State<MergeBoardView> {
  Offset? _panStart;

  void _onPanStart(DragStartDetails details) {
    if (!widget.playable) return;
    _panStart = details.localPosition;
  }

  void _onPanEnd(DragEndDetails details) {
    if (!widget.playable || _panStart == null) return;
    final v = details.velocity.pixelsPerSecond;
    // Prefer velocity; fall back to a short drag distance if needed.
    var dx = v.dx;
    var dy = v.dy;
    if (dx.abs() < 80 && dy.abs() < 80) {
      // Ignore tiny flicks.
      _panStart = null;
      return;
    }
    if (dx.abs() > dy.abs()) {
      widget.onSwipe(dx > 0 ? Direction.right : Direction.left);
    } else {
      widget.onSwipe(dy > 0 ? Direction.down : Direction.up);
    }
    _panStart = null;
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.controller.game;
    final side = game.size.side;
    final move = widget.lastMove;
    final slideT = Curves.easeOutCubic.transform(widget.slideProgress);
    final popT = Curves.easeOutBack.transform(widget.popProgress);

    return LayoutBuilder(
      builder: (context, box) {
        final boardSize = math.min(box.maxWidth, box.maxHeight);
        const pad = 10.0;
        const gap = 8.0;
        final cell = (boardSize - 2 * pad - gap * (side - 1)) / side;

        Offset cellOrigin(int row, int col) => Offset(
              pad + col * (cell + gap),
              pad + row * (cell + gap),
            );

        // During slide: show tiles at interpolated positions from last move.
        final positions = <int, _DrawnTile>{};
        if (move != null && widget.slideProgress < 1) {
          for (final m in move.motions) {
            if (m.spawned) continue;
            if (m.merged) continue; // merge product appears after slide
            final from = cellOrigin(m.fromRow, m.fromCol);
            final to = cellOrigin(m.toRow, m.toCol);
            final pos = Offset.lerp(from, to, slideT)!;
            positions[m.id] = _DrawnTile(
              id: m.id,
              value: m.value,
              offset: pos,
              pop: 0,
              opacity: 1,
            );
          }
        } else {
          for (final t in game.tiles) {
            var pop = 0.0;
            if (move != null) {
              for (final m in move.motions) {
                if (m.merged && m.id == t.id) {
                  pop = popT;
                }
                if (m.spawned && m.id == t.id) {
                  pop = popT * 0.7;
                }
              }
            }
            positions[t.id] = _DrawnTile(
              id: t.id,
              value: t.value,
              offset: cellOrigin(t.row, t.col),
              pop: pop,
              opacity: 1,
            );
          }
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: _onPanStart,
          onPanEnd: _onPanEnd,
          child: SizedBox(
            width: boardSize,
            height: boardSize,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF3A2418),
                    Color(0xFF24140E),
                    Color(0xFF1A100C),
                  ],
                ),
                border: Border.all(color: GemMerge.gold, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: GemMerge.gold.withValues(alpha: 0.22),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Empty sockets.
                  for (var r = 0; r < side; r++)
                    for (var c = 0; c < side; c++)
                      Positioned(
                        left: cellOrigin(r, c).dx,
                        top: cellOrigin(r, c).dy,
                        width: cell,
                        height: cell,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: GemMerge.velvet.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(cell * 0.14),
                            border: Border.all(
                              color: GemMerge.gold.withValues(alpha: 0.18),
                            ),
                          ),
                        ),
                      ),
                  for (final drawn in positions.values)
                    Positioned(
                      left: drawn.offset.dx,
                      top: drawn.offset.dy,
                      width: cell,
                      height: cell,
                      child: GemTile(
                        value: drawn.value,
                        size: cell,
                        pop: drawn.pop,
                        opacity: drawn.opacity,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DrawnTile {
  const _DrawnTile({
    required this.id,
    required this.value,
    required this.offset,
    required this.pop,
    required this.opacity,
  });

  final int id;
  final int value;
  final Offset offset;
  final double pop;
  final double opacity;
}
