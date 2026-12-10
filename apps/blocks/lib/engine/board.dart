import 'package:flutter/foundation.dart';

import 'piece.dart';
import 'scoring.dart';

/// What one successful drop changed, so the screen can animate it.
@immutable
class PlacementResult {
  const PlacementResult({
    required this.piece,
    required this.row,
    required this.col,
    required this.filled,
    required this.clearedRows,
    required this.clearedCols,
    required this.clearedCells,
    required this.clearedColors,
    required this.score,
    required this.comboAfter,
  });

  final BlockPiece piece;
  final int row;
  final int col;

  /// Board cells the piece filled (before clears).
  final List<CellOffset> filled;
  final List<int> clearedRows;
  final List<int> clearedCols;

  /// Cells removed by the line clear (may overlap a just-placed cell).
  final List<CellOffset> clearedCells;

  /// Color index of each [clearedCells] entry, captured before emptying.
  final List<int> clearedColors;
  final ScoreEvent score;
  final int comboAfter;

  int get linesCleared => clearedRows.length + clearedCols.length;
}

/// An 8×8 block board. Cell values are color indexes (0–7), or −1 empty.
class BlockBoard {
  BlockBoard({List<int>? cells})
    : cells = cells ?? List<int>.filled(size * size, empty);

  static const int size = 8;
  static const int empty = -1;

  final List<int> cells;

  int index(int row, int col) => row * size + col;

  int at(int row, int col) => cells[index(row, col)];

  bool inBounds(int row, int col) =>
      row >= 0 && row < size && col >= 0 && col < size;

  bool isEmpty(int row, int col) => at(row, col) == empty;

  int get filledCount {
    var n = 0;
    for (final v in cells) {
      if (v != empty) n++;
    }
    return n;
  }

  /// True if every cell of [piece] fits empty on the board with its
  /// top-left at ([row], [col]).
  bool canPlace(BlockPiece piece, int row, int col) {
    for (final c in piece.cells) {
      final r = row + c.row;
      final k = col + c.col;
      if (!inBounds(r, k) || !isEmpty(r, k)) return false;
    }
    return true;
  }

  /// True if [piece] fits in at least one position on the board.
  bool canPlaceAnywhere(BlockPiece piece) {
    final maxRow = size - piece.height;
    final maxCol = size - piece.width;
    for (var r = 0; r <= maxRow; r++) {
      for (var c = 0; c <= maxCol; c++) {
        if (canPlace(piece, r, c)) return true;
      }
    }
    return false;
  }

  /// Places [piece] at ([row], [col]), clears full rows and columns at the
  /// same time, and returns what changed. Null if the drop is illegal.
  PlacementResult? place(
    BlockPiece piece,
    int row,
    int col, {
    required int comboBefore,
  }) {
    if (!canPlace(piece, row, col)) return null;

    final filled = piece.placedAt(row, col);
    for (final c in filled) {
      cells[index(c.row, c.col)] = piece.colorIndex;
    }

    final fullRows = <int>[];
    final fullCols = <int>[];
    for (var r = 0; r < size; r++) {
      if (_rowFull(r)) fullRows.add(r);
    }
    for (var c = 0; c < size; c++) {
      if (_colFull(c)) fullCols.add(c);
    }

    final clearedCells = <CellOffset>[];
    final clearedColors = <int>[];
    final seen = <int>{};
    for (final r in fullRows) {
      for (var c = 0; c < size; c++) {
        final i = index(r, c);
        if (seen.add(i) && cells[i] != empty) {
          clearedCells.add(CellOffset(r, c));
          clearedColors.add(cells[i]);
        }
      }
    }
    for (final c in fullCols) {
      for (var r = 0; r < size; r++) {
        final i = index(r, c);
        if (seen.add(i) && cells[i] != empty) {
          clearedCells.add(CellOffset(r, c));
          clearedColors.add(cells[i]);
        }
      }
    }

    // Clear rows and columns together (cells at intersections once).
    for (final cell in clearedCells) {
      cells[index(cell.row, cell.col)] = empty;
    }

    final lines = fullRows.length + fullCols.length;
    final points = scoreFor(
      cellsPlaced: filled.length,
      linesCleared: lines,
      comboBefore: comboBefore,
    );
    final comboAfter = lines > 0 ? comboBefore + 1 : 0;

    return PlacementResult(
      piece: piece,
      row: row,
      col: col,
      filled: filled,
      clearedRows: fullRows,
      clearedCols: fullCols,
      clearedCells: clearedCells,
      clearedColors: clearedColors,
      score: ScoreEvent(
        cellsPlaced: filled.length,
        linesCleared: lines,
        cellsCleared: clearedCells.length,
        comboBefore: comboBefore,
        points: points,
      ),
      comboAfter: comboAfter,
    );
  }

  bool _rowFull(int row) {
    for (var c = 0; c < size; c++) {
      if (isEmpty(row, c)) return false;
    }
    return true;
  }

  bool _colFull(int col) {
    for (var r = 0; r < size; r++) {
      if (isEmpty(r, col)) return false;
    }
    return true;
  }

  /// Empties [count] filled cells chosen by [pick], for a continue.
  /// Returns how many were cleared.
  int clearRandomFilled(int count, int Function(int max) pick) {
    final filled = <int>[
      for (var i = 0; i < cells.length; i++)
        if (cells[i] != empty) i,
    ];
    if (filled.isEmpty || count <= 0) return 0;
    var cleared = 0;
    final n = count.clamp(0, filled.length);
    for (var k = 0; k < n; k++) {
      final choice = pick(filled.length);
      final i = filled.removeAt(choice);
      cells[i] = empty;
      cleared++;
    }
    return cleared;
  }

  List<int> toList() => List<int>.from(cells);

  factory BlockBoard.fromList(List<int> values) {
    assert(values.length == size * size);
    return BlockBoard(cells: List<int>.from(values));
  }
}
