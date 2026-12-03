import 'difficulty.dart';

/// Where the mines are on one board, and where the ship sits. It never
/// changes during a game (the game's progress lives in `MineGame`).
///
/// Cells are numbered row by row from the top left: cell `i` is in column
/// `i % columns` and row `i ~/ columns`.
class MineBoard {
  MineBoard({
    required this.difficulty,
    required this.seed,
    required this.columns,
    required this.rows,
    required List<bool> mines,
    this.dailyKey,
    this.noGuess = true,
  }) : assert(mines.length == columns * rows),
       mines = List.unmodifiable(mines),
       ship = List.unmodifiable(shipCells(columns, rows)) {
    neighbours = List.unmodifiable([
      for (var i = 0; i < cells; i++) List<int>.unmodifiable(_around(i)),
    ]);
    counts = List.unmodifiable([
      for (var i = 0; i < cells; i++)
        neighbours[i].where((n) => this.mines[n]).length,
    ]);
    opening = List.unmodifiable(_flood(ship));
  }

  /// How long the ship is, in cells. It lies bow-up in the middle column.
  static const shipLength = 3;

  final Difficulty difficulty;
  final int seed;
  final int columns;
  final int rows;

  /// True where there is a mine.
  final List<bool> mines;

  /// The date key (e.g. `2026-12-03`) if this is a daily board.
  final String? dailyKey;

  /// True if the board can be finished from the opening by reasoning
  /// alone, with no guess (as far as `MineSolver` can tell).
  final bool noGuess;

  /// The cells the ship covers, bow first.
  final List<int> ship;

  /// The cells touching each cell (up to eight).
  late final List<List<int>> neighbours;

  /// How many mines touch each cell.
  late final List<int> counts;

  /// The water that is already clear when the game starts: the ship, the
  /// cells around it, and whatever open water that leads to.
  late final List<int> opening;

  bool get isDaily => dailyKey != null;
  int get cells => columns * rows;
  int get mineCount => mines.where((m) => m).length;
  int get safeCount => cells - mineCount;

  int columnOf(int i) => i % columns;
  int rowOf(int i) => i ~/ columns;
  bool isShip(int i) => ship.contains(i);

  /// The ship's cells on a board of this size.
  static List<int> shipCells(int columns, int rows) {
    final column = columns ~/ 2;
    final top = rows ~/ 2 - shipLength ~/ 2;
    return [for (var k = 0; k < shipLength; k++) (top + k) * columns + column];
  }

  /// The ship and every cell touching it. No mine is ever laid here, so
  /// the ship always starts in clear water.
  static Set<int> safeZone(int columns, int rows) {
    final zone = <int>{};
    for (final cell in shipCells(columns, rows)) {
      final c = cell % columns;
      final r = cell ~/ columns;
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          final nc = c + dc;
          final nr = r + dr;
          if (nc >= 0 && nc < columns && nr >= 0 && nr < rows) {
            zone.add(nr * columns + nc);
          }
        }
      }
    }
    return zone;
  }

  /// How far apart two cells are, counting diagonal steps as one.
  int distance(int a, int b) {
    final dc = (columnOf(a) - columnOf(b)).abs();
    final dr = (rowOf(a) - rowOf(b)).abs();
    return dc > dr ? dc : dr;
  }

  /// How far a cell is from the nearest part of the ship.
  int distanceFromShip(int i) {
    var best = distance(i, ship.first);
    for (final s in ship.skip(1)) {
      final d = distance(i, s);
      if (d < best) best = d;
    }
    return best;
  }

  /// Every cell that opens when [starts] are revealed: the cells
  /// themselves and, wherever a cell touches no mine, its neighbours too,
  /// and so on. Cells in [blocked] (buoys) stay closed and stop the
  /// spread. Mines among [starts] are returned as they are; the spread
  /// never reaches a mine on its own.
  List<int> _flood(Iterable<int> starts, {bool Function(int)? blocked}) {
    final seen = <int>{};
    final queue = <int>[];
    for (final s in starts) {
      if (seen.add(s)) queue.add(s);
    }
    for (var head = 0; head < queue.length; head++) {
      final i = queue[head];
      if (mines[i] || counts[i] != 0) continue;
      for (final n in neighbours[i]) {
        if (blocked != null && blocked(n)) continue;
        if (seen.add(n)) queue.add(n);
      }
    }
    return queue;
  }

  /// See [_flood]. The result is in the order the water opens.
  List<int> flood(Iterable<int> starts, {bool Function(int)? blocked}) =>
      _flood(starts, blocked: blocked);

  List<int> _around(int i) {
    final c = columnOf(i);
    final r = rowOf(i);
    return [
      for (var dr = -1; dr <= 1; dr++)
        for (var dc = -1; dc <= 1; dc++)
          if ((dr != 0 || dc != 0) &&
              c + dc >= 0 &&
              c + dc < columns &&
              r + dr >= 0 &&
              r + dr < rows)
            (r + dr) * columns + c + dc,
    ];
  }

  Map<String, dynamic> toJson() => {
    'difficulty': difficulty.name,
    'seed': seed,
    'columns': columns,
    'rows': rows,
    'mines': [for (final m in mines) m ? '1' : '0'].join(),
    'daily': dailyKey,
    'noGuess': noGuess,
  };

  /// Throws if the data is damaged (the caller treats that as "no save").
  factory MineBoard.fromJson(Map<String, dynamic> json) {
    final columns = json['columns'] as int;
    final rows = json['rows'] as int;
    final mines = json['mines'] as String;
    if (columns < 3 || rows < shipLength + 2 || columns.isEven || rows.isEven) {
      throw const FormatException('bad board size');
    }
    if (mines.length != columns * rows) {
      throw const FormatException('bad mine list');
    }
    final layout = [for (final unit in mines.codeUnits) unit == 0x31];
    if (safeZone(columns, rows).any((i) => layout[i])) {
      throw const FormatException('a mine under the ship');
    }
    return MineBoard(
      difficulty: Difficulty.fromName(json['difficulty'] as String?),
      seed: json['seed'] as int,
      columns: columns,
      rows: rows,
      mines: layout,
      dailyKey: json['daily'] as String?,
      noGuess: (json['noGuess'] as bool?) ?? false,
    );
  }
}
