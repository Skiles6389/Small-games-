import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/board.dart';
import '../engine/piece.dart';
import '../game/game_controller.dart';
import 'block_colors.dart';
import 'piece_view.dart';

/// How far above the finger the dragged piece is drawn, so the hand does
/// not hide it.
const dragLift = 96.0;

/// The 8×8 board plus the tray of three pieces, with drag-to-place.
class BlockBoardView extends StatefulWidget {
  const BlockBoardView({
    super.key,
    required this.controller,
    required this.playable,
    this.clearingCells = const {},
    this.onClearAnimationDone,
  });

  final GameController controller;
  final bool playable;

  /// Cells currently playing a clear flash (board indexes).
  final Set<int> clearingCells;
  final VoidCallback? onClearAnimationDone;

  @override
  State<BlockBoardView> createState() => _BlockBoardViewState();
}

class _BlockBoardViewState extends State<BlockBoardView> {
  final _boardKey = GlobalKey();
  final _stackKey = GlobalKey();
  int? _dragTrayIndex;
  Offset? _dragFingerLocal;
  (int row, int col)? _ghostOrigin;
  bool _ghostValid = false;

  GameController get _c => widget.controller;

  Offset? _toStackLocal(Offset global) {
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.globalToLocal(global);
  }

  void _startDrag(int trayIndex, Offset global) {
    if (!widget.playable) return;
    setState(() {
      _dragTrayIndex = trayIndex;
      _dragFingerLocal = _toStackLocal(global);
      _ghostOrigin = null;
      _ghostValid = false;
    });
  }

  void _updateDrag(Offset global) {
    if (_dragTrayIndex == null) return;
    final piece = _c.game.tray[_dragTrayIndex!];
    if (piece == null) return;
    final fingerLocal = _toStackLocal(global);
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      setState(() => _dragFingerLocal = fingerLocal);
      return;
    }

    final cell = box.size.width / BlockBoard.size;
    // The piece is drawn above the finger; aim using that lifted center.
    final aim = global.translate(0, -dragLift);
    final local = box.globalToLocal(aim);
    // Anchor: center of the piece maps to the finger aim point.
    final originCol =
        ((local.dx / cell) - piece.width / 2).round().clamp(
          0,
          BlockBoard.size - piece.width,
        );
    final originRow =
        ((local.dy / cell) - piece.height / 2).round().clamp(
          0,
          BlockBoard.size - piece.height,
        );
    final valid = _c.game.board.canPlace(piece, originRow, originCol);
    setState(() {
      _dragFingerLocal = fingerLocal;
      _ghostOrigin = (originRow, originCol);
      _ghostValid = valid;
    });
  }

  void _endDrag() {
    final trayIndex = _dragTrayIndex;
    final origin = _ghostOrigin;
    final valid = _ghostValid;
    setState(() {
      _dragTrayIndex = null;
      _dragFingerLocal = null;
      _ghostOrigin = null;
      _ghostValid = false;
    });
    if (trayIndex == null || origin == null || !valid) {
      if (trayIndex != null) {
        GameServices.of(context).feedback.play(FeedbackEvent.error);
      }
      return;
    }
    _c.place(trayIndex, origin.$1, origin.$2);
  }

  void _cancelDrag() {
    setState(() {
      _dragTrayIndex = null;
      _dragFingerLocal = null;
      _ghostOrigin = null;
      _ghostValid = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final palette = BlockPalette.ofTheme(colors);
    final game = _c.game;

    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSide = constraints.maxWidth.clamp(0.0, constraints.maxHeight * 0.72);
        final cell = boardSide / BlockBoard.size;
        final trayCell = (boardSide / 12).clamp(18.0, 28.0);

        return Stack(
          key: _stackKey,
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                _BoardGrid(
                  key: _boardKey,
                  side: boardSide,
                  board: game.board,
                  palette: palette,
                  colors: colors,
                  clearingCells: widget.clearingCells,
                  ghost: _ghostOrigin == null ||
                          _dragTrayIndex == null ||
                          game.tray[_dragTrayIndex!] == null
                      ? null
                      : (
                          piece: game.tray[_dragTrayIndex!]!,
                          row: _ghostOrigin!.$1,
                          col: _ghostOrigin!.$2,
                          valid: _ghostValid,
                        ),
                ),
                const SizedBox(height: 18),
                _TrayRow(
                  tray: game.tray,
                  palette: palette,
                  cellSize: trayCell,
                  hiddenIndex: _dragTrayIndex,
                  enabled: widget.playable,
                  onDragStart: _startDrag,
                  onDragUpdate: _updateDrag,
                  onDragEnd: _endDrag,
                  onDragCancel: _cancelDrag,
                ),
              ],
            ),
            if (_dragTrayIndex != null &&
                _dragFingerLocal != null &&
                game.tray[_dragTrayIndex!] != null)
              _FloatingPiece(
                localFinger: _dragFingerLocal!,
                piece: game.tray[_dragTrayIndex!]!,
                cellSize: cell * 0.92,
                palette: palette,
              ),
          ],
        );
      },
    );
  }
}

class _BoardGrid extends StatelessWidget {
  const _BoardGrid({
    super.key,
    required this.side,
    required this.board,
    required this.palette,
    required this.colors,
    required this.clearingCells,
    required this.ghost,
  });

  final double side;
  final BlockBoard board;
  final BlockPalette palette;
  final CalmColors colors;
  final Set<int> clearingCells;
  final ({BlockPiece piece, int row, int col, bool valid})? ghost;

  @override
  Widget build(BuildContext context) {
    final cell = side / BlockBoard.size;
    final gap = cell * 0.08;
    final brick = cell - gap;

    final ghostCells = <int>{};
    if (ghost != null) {
      for (final c in ghost!.piece.placedAt(ghost!.row, ghost!.col)) {
        ghostCells.add(board.index(c.row, c.col));
      }
    }

    return Container(
      width: side,
      height: side,
      padding: EdgeInsets.all(gap / 2),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.boxLine, width: 2),
      ),
      child: Stack(
        children: [
          for (var r = 0; r < BlockBoard.size; r++)
            for (var c = 0; c < BlockBoard.size; c++)
              Positioned(
                left: c * cell + gap / 2,
                top: r * cell + gap / 2,
                width: brick,
                height: brick,
                child: _Cell(
                  value: board.at(r, c),
                  palette: palette,
                  emptyColor: colors.surfaceHigh,
                  clearing: clearingCells.contains(board.index(r, c)),
                  ghost: ghostCells.contains(board.index(r, c)),
                  ghostValid: ghost?.valid ?? false,
                  ghostColor: ghost == null
                      ? null
                      : palette.of(ghost!.piece.colorIndex),
                ),
              ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.value,
    required this.palette,
    required this.emptyColor,
    required this.clearing,
    required this.ghost,
    required this.ghostValid,
    required this.ghostColor,
  });

  final int value;
  final BlockPalette palette;
  final Color emptyColor;
  final bool clearing;
  final bool ghost;
  final bool ghostValid;
  final Color? ghostColor;

  @override
  Widget build(BuildContext context) {
    Color fill = emptyColor;
    if (value != BlockBoard.empty) {
      fill = palette.of(value);
    } else if (ghost && ghostColor != null) {
      fill = ghostValid
          ? ghostColor!.withValues(alpha: 0.4)
          : const Color(0x55E8918C);
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: clearing ? Colors.white.withValues(alpha: 0.85) : fill,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

class _TrayRow extends StatelessWidget {
  const _TrayRow({
    required this.tray,
    required this.palette,
    required this.cellSize,
    required this.hiddenIndex,
    required this.enabled,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final List<BlockPiece?> tray;
  final BlockPalette palette;
  final double cellSize;
  final int? hiddenIndex;
  final bool enabled;
  final void Function(int index, Offset global) onDragStart;
  final void Function(Offset global) onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onDragCancel;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Row(
      children: [
        for (var i = 0; i < tray.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _TraySlot(
              piece: tray[i],
              palette: palette,
              cellSize: cellSize,
              hidden: hiddenIndex == i,
              enabled: enabled && tray[i] != null,
              colors: colors,
              onDragStart: (g) => onDragStart(i, g),
              onDragUpdate: onDragUpdate,
              onDragEnd: onDragEnd,
              onDragCancel: onDragCancel,
            ),
          ),
        ],
      ],
    );
  }
}

class _TraySlot extends StatelessWidget {
  const _TraySlot({
    required this.piece,
    required this.palette,
    required this.cellSize,
    required this.hidden,
    required this.enabled,
    required this.colors,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final BlockPiece? piece;
  final BlockPalette palette;
  final double cellSize;
  final bool hidden;
  final bool enabled;
  final CalmColors colors;
  final void Function(Offset global) onDragStart;
  final void Function(Offset global) onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onDragCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: cellSize * 5.2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.gridLine),
      ),
      child: piece == null || hidden
          ? const SizedBox.shrink()
          : Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: enabled
                  ? (e) => onDragStart(e.position)
                  : null,
              onPointerMove: enabled
                  ? (e) => onDragUpdate(e.position)
                  : null,
              onPointerUp: enabled ? (_) => onDragEnd() : null,
              onPointerCancel: enabled ? (_) => onDragCancel() : null,
              child: Opacity(
                opacity: enabled ? 1 : 0.45,
                child: PieceView(
                  piece: piece!,
                  cellSize: cellSize,
                  palette: palette,
                ),
              ),
            ),
    );
  }
}

class _FloatingPiece extends StatelessWidget {
  const _FloatingPiece({
    required this.localFinger,
    required this.piece,
    required this.cellSize,
    required this.palette,
  });

  final Offset localFinger;
  final BlockPiece piece;
  final double cellSize;
  final BlockPalette palette;

  @override
  Widget build(BuildContext context) {
    final width = piece.width * cellSize;
    final height = piece.height * cellSize;
    return Positioned(
      left: localFinger.dx - width / 2,
      top: localFinger.dy - dragLift - height / 2,
      child: IgnorePointer(
        child: PieceView(
          piece: piece,
          cellSize: cellSize,
          palette: palette,
          opacity: 0.95,
        ),
      ),
    );
  }
}
