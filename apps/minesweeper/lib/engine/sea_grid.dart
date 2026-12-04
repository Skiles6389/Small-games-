/// The shape of a sea of a given size: which cells touch which. It is
/// worked out once for each size and shared by every board of that size.
///
/// Cells are numbered row by row from the top left: cell `i` is in column
/// `i % columns` and row `i ~/ columns`.
class SeaGrid {
  factory SeaGrid(int columns, int rows) =>
      _known[(columns, rows)] ??= SeaGrid._(columns, rows);

  SeaGrid._(this.columns, this.rows)
    : neighbours = List.unmodifiable([
        for (var i = 0; i < columns * rows; i++)
          List<int>.unmodifiable(_within(columns, rows, i, 1)),
      ]),
      near = List.unmodifiable([
        for (var i = 0; i < columns * rows; i++)
          List<int>.unmodifiable(_within(columns, rows, i, 2)),
      ]);

  static final Map<(int, int), SeaGrid> _known = {};

  final int columns;
  final int rows;

  /// The cells touching each cell (up to eight).
  final List<List<int>> neighbours;

  /// The cells within two steps of each cell (up to twenty-four): the
  /// ones whose numbers can share a neighbour with it.
  final List<List<int>> near;

  int get cells => columns * rows;

  static List<int> _within(int columns, int rows, int i, int reach) {
    final c = i % columns;
    final r = i ~/ columns;
    return [
      for (var dr = -reach; dr <= reach; dr++)
        for (var dc = -reach; dc <= reach; dc++)
          if ((dr != 0 || dc != 0) &&
              c + dc >= 0 &&
              c + dc < columns &&
              r + dr >= 0 &&
              r + dr < rows)
            (r + dr) * columns + c + dc,
    ];
  }
}
