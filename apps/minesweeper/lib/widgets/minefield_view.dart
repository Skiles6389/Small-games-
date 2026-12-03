import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/mine_board.dart';
import '../game/game_controller.dart';
import '../scenery/scenery_backdrop.dart';
import 'minefield_board.dart';

/// Fits the board into the space it is given.
///
/// Normally the whole board is shown, as large as it will go. Only when
/// that would make the cells too small to tap (a big board on a small
/// phone) does it switch to a larger board that can be dragged around and
/// pinched to zoom.
///
/// [overlays] (the pause and game-over panels) are laid over the board.
class MinefieldView extends StatefulWidget {
  const MinefieldView({
    super.key,
    required this.controller,
    this.overlays = const [],
    this.onBlastDone,
    this.onAllClearDone,
  });

  final GameController controller;
  final List<Widget> overlays;
  final VoidCallback? onBlastDone;
  final VoidCallback? onAllClearDone;

  /// The smallest cell that is still comfortable to tap. If the whole
  /// board only fits with smaller cells, the board becomes draggable.
  static const minFitCell = 26.0;

  /// The cell size of a draggable board.
  static const panCell = 34.0;

  /// The width of the strip of sea and islands round a draggable board.
  static const panShore = 84.0;

  /// Cells never grow beyond this, even on a tablet.
  static const maxCell = 52.0;

  /// A cell this big is big enough (the Medium sea's are a little
  /// smaller on an ordinary phone). A sea whose cells would be bigger
  /// gives up to [islandRoom] on every side to the islands around it, but
  /// never so much that its cells get smaller than this.
  static const comfortableCell = 34.0;
  static const islandRoom = 28.0;

  /// The smallest sea is lower than the game-over panel's text and
  /// buttons need on a narrow phone. So the [overlays] may reach past the
  /// edges of a small sea, up to this size, where the screen has the
  /// room.
  static const minCoverHeight = 430.0;
  static const minCoverWidth = 366.0;

  /// The cell size at which the whole of [board] fits in [space], or null
  /// if that would be too small to tap (see [minFitCell]).
  static double? fitCell(MineBoard board, Size space) {
    double fill(Size room) =>
        math.min(room.width / board.columns, room.height / board.rows);
    final fit = fill(space);
    if (fit < minFitCell) return null;
    // Where the cells would be bigger than they need to be, the sea
    // stands back from the edges instead, and leaves room for islands.
    final roomy = fill(
      Size(space.width - 2 * islandRoom, space.height - 2 * islandRoom),
    );
    return math.min(math.min(fit, math.max(roomy, comfortableCell)), maxCell);
  }

  @override
  State<MinefieldView> createState() => _MinefieldViewState();
}

class _MinefieldViewState extends State<MinefieldView> {
  TransformationController? _pan;
  Size? _panSpace;
  bool _panned = false;

  @override
  void dispose() {
    _pan?.dispose();
    super.dispose();
  }

  /// Starts a draggable board with the ship in the middle of the view.
  /// [boardSize] is the whole of what can be dragged: the sea and the
  /// strip of islands round it.
  TransformationController _panFor(Size space, Size boardSize) {
    if (_pan != null && _panSpace == space) return _pan!;
    _pan?.dispose();
    _panSpace = space;
    final board = widget.controller.game.board;
    final ship =
        MinefieldBoard.cellCenter(
          board,
          MinefieldView.panCell,
          board.ship[board.ship.length ~/ 2],
        ) +
        const Offset(MinefieldView.panShore, MinefieldView.panShore);
    double start(double view, double content, double focus) => content <= view
        ? (view - content) / 2
        : (view / 2 - focus).clamp(view - content, 0.0);
    return _pan = TransformationController(
      Matrix4.translationValues(
        start(space.width, boardSize.width, ship.dx),
        start(space.height, boardSize.height, ship.dy),
        0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = widget.controller.game.board;
    return LayoutBuilder(
      builder: (context, constraints) {
        final space = constraints.biggest;
        final fit = MinefieldView.fitCell(board, space);
        if (fit != null) {
          final sea = MinefieldBoard.sizeFor(board, fit);
          final cover = Size(
            math.min(
              space.width,
              math.max(sea.width, MinefieldView.minCoverWidth),
            ),
            math.min(
              space.height,
              math.max(sea.height, MinefieldView.minCoverHeight),
            ),
          );
          return Stack(
            children: [
              Center(
                // The islands around the sea stay off the board.
                child: SceneryKeepClear(
                  covers: true,
                  child: SizedBox.fromSize(
                    size: sea,
                    child: MinefieldBoard(
                      controller: widget.controller,
                      cellSize: fit,
                      onBlastDone: widget.onBlastDone,
                      onAllClearDone: widget.onAllClearDone,
                    ),
                  ),
                ),
              ),
              for (final overlay in widget.overlays)
                Center(
                  child: SizedBox.fromSize(size: cover, child: overlay),
                ),
            ],
          );
        }

        // Too big for this screen: a board to drag around, with a strip of
        // sea and islands round it to drag into view.
        const cell = MinefieldView.panCell;
        const shore = MinefieldView.panShore;
        final size =
            MinefieldBoard.sizeFor(board, cell) +
            const Offset(shore * 2, shore * 2);
        final whole = math.min(
          space.width / size.width,
          space.height / size.height,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: SceneryKeepClear(
                covers: true,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: InteractiveViewer(
                    key: const ValueKey('minefield-pan'),
                    constrained: false,
                    transformationController: _panFor(space, size),
                    minScale: whole.clamp(0.3, 1.0),
                    maxScale: 1.6,
                    boundaryMargin: EdgeInsets.symmetric(
                      horizontal: math.max(0, space.width - size.width) / 2 + 6,
                      vertical: math.max(0, space.height - size.height) / 2 + 6,
                    ),
                    onInteractionStart: (_) {
                      if (!_panned) setState(() => _panned = true);
                    },
                    child: SceneryBackdrop(
                      seed: islandSeed(board),
                      moving:
                          !widget.controller.isPaused &&
                          !widget.controller.game.isOver,
                      // Its edges are not the edges of the screen.
                      runsOffEdges: false,
                      child: Padding(
                        padding: const EdgeInsets.all(shore),
                        child: SceneryKeepClear(
                          covers: true,
                          child: MinefieldBoard(
                            controller: widget.controller,
                            cellSize: cell,
                            // It can be zoomed here: draw it fresh, so it
                            // is sharp.
                            keepSeaAsPicture: false,
                            onBlastDone: widget.onBlastDone,
                            onAllClearDone: widget.onAllClearDone,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Until the player has tried it, say that the board moves.
            Positioned(
              left: 0,
              right: 0,
              bottom: 8,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: _panned ? 0 : 1,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Text(
                          'Drag to look around · pinch to zoom',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            for (final overlay in widget.overlays)
              Positioned.fill(child: overlay),
          ],
        );
      },
    );
  }
}
