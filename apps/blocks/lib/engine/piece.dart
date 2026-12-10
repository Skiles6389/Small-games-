import 'package:flutter/foundation.dart';

/// One filled cell of a piece, relative to the piece's top-left corner.
@immutable
class CellOffset {
  const CellOffset(this.row, this.col);

  final int row;
  final int col;

  @override
  bool operator ==(Object other) =>
      other is CellOffset && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);
}

/// A fixed shape that can be dropped on the board. Pieces do not rotate.
@immutable
class BlockPiece {
  const BlockPiece({
    required this.id,
    required this.cells,
    required this.colorIndex,
  });

  /// Stable name used when saving games ("h3", "l4_0", …).
  final String id;

  /// Occupied cells, relative to (0, 0). Always normalized so the smallest
  /// row and column are zero.
  final List<CellOffset> cells;

  /// Index into the game's color palette (0–7).
  final int colorIndex;

  int get width {
    var max = 0;
    for (final c in cells) {
      if (c.col > max) max = c.col;
    }
    return max + 1;
  }

  int get height {
    var max = 0;
    for (final c in cells) {
      if (c.row > max) max = c.row;
    }
    return max + 1;
  }

  int get size => cells.length;

  /// Absolute board cells this piece would cover if its top-left sat at
  /// ([row], [col]).
  List<CellOffset> placedAt(int row, int col) => [
    for (final c in cells) CellOffset(row + c.row, col + c.col),
  ];

  Map<String, dynamic> toJson() => {
    'id': id,
    'color': colorIndex,
  };

  /// Looks the piece up in [PieceCatalog.all] by id. Returns null if the
  /// save refers to a shape this build does not know.
  static BlockPiece? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final id = json['id'] as String?;
    if (id == null) return null;
    final catalog = PieceCatalog.byId[id];
    if (catalog == null) return null;
    final color = json['color'] as int?;
    if (color == null || color == catalog.colorIndex) return catalog;
    return BlockPiece(id: catalog.id, cells: catalog.cells, colorIndex: color);
  }
}

/// The standard set of pieces. Every orientation is its own entry because
/// pieces never rotate in play.
abstract final class PieceCatalog {
  static BlockPiece _p(String id, int color, List<(int, int)> cells) {
    final offsets = [for (final (r, c) in cells) CellOffset(r, c)];
    return BlockPiece(id: id, cells: offsets, colorIndex: color);
  }

  static final List<BlockPiece> all = [
    // Single and straight lines.
    _p('o1', 0, [(0, 0)]),
    _p('h2', 1, [(0, 0), (0, 1)]),
    _p('h3', 1, [(0, 0), (0, 1), (0, 2)]),
    _p('h4', 2, [(0, 0), (0, 1), (0, 2), (0, 3)]),
    _p('h5', 2, [(0, 0), (0, 1), (0, 2), (0, 3), (0, 4)]),
    _p('v2', 1, [(0, 0), (1, 0)]),
    _p('v3', 1, [(0, 0), (1, 0), (2, 0)]),
    _p('v4', 2, [(0, 0), (1, 0), (2, 0), (3, 0)]),
    _p('v5', 2, [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0)]),

    // Squares.
    _p('sq2', 3, [(0, 0), (0, 1), (1, 0), (1, 1)]),
    _p('sq3', 3, [
      (0, 0), (0, 1), (0, 2),
      (1, 0), (1, 1), (1, 2),
      (2, 0), (2, 1), (2, 2),
    ]),

    // Small L (3 cells), four orientations.
    _p('l3_0', 4, [(0, 0), (1, 0), (1, 1)]),
    _p('l3_1', 4, [(0, 0), (0, 1), (1, 0)]),
    _p('l3_2', 4, [(0, 0), (0, 1), (1, 1)]),
    _p('l3_3', 4, [(0, 1), (1, 0), (1, 1)]),

    // Big L (4 cells).
    _p('l4_0', 5, [(0, 0), (1, 0), (2, 0), (2, 1)]),
    _p('l4_1', 5, [(0, 0), (0, 1), (0, 2), (1, 0)]),
    _p('l4_2', 5, [(0, 0), (0, 1), (1, 1), (2, 1)]),
    _p('l4_3', 5, [(0, 2), (1, 0), (1, 1), (1, 2)]),

    // J shapes (mirror of L).
    _p('j4_0', 5, [(0, 1), (1, 1), (2, 0), (2, 1)]),
    _p('j4_1', 5, [(0, 0), (1, 0), (1, 1), (1, 2)]),
    _p('j4_2', 5, [(0, 0), (0, 1), (1, 0), (2, 0)]),
    _p('j4_3', 5, [(0, 0), (0, 1), (0, 2), (1, 2)]),

    // T shapes.
    _p('t4_0', 6, [(0, 0), (0, 1), (0, 2), (1, 1)]),
    _p('t4_1', 6, [(0, 1), (1, 0), (1, 1), (2, 1)]),
    _p('t4_2', 6, [(0, 1), (1, 0), (1, 1), (1, 2)]),
    _p('t4_3', 6, [(0, 0), (1, 0), (1, 1), (2, 0)]),

    // S and Z.
    _p('s4_0', 7, [(0, 1), (0, 2), (1, 0), (1, 1)]),
    _p('s4_1', 7, [(0, 0), (1, 0), (1, 1), (2, 1)]),
    _p('z4_0', 7, [(0, 0), (0, 1), (1, 1), (1, 2)]),
    _p('z4_1', 7, [(0, 1), (1, 0), (1, 1), (2, 0)]),
  ];

  static final Map<String, BlockPiece> byId = {
    for (final p in all) p.id: p,
  };
}
