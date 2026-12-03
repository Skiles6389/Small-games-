import 'package:minesweeper/engine/difficulty.dart';
import 'package:minesweeper/engine/mine_board.dart';
import 'package:minesweeper/game/mine_game.dart';

/// A board drawn by hand: `*` is a mine, anything else is water. The ship
/// always sits in the middle (three cells, bow up), so the middle column of
/// the three middle rows, and everything touching it, must be mine-free.
MineBoard boardFrom(List<String> rows, {String? dailyKey}) {
  final columns = rows.first.length;
  assert(rows.every((r) => r.length == columns));
  return MineBoard(
    difficulty: Difficulty.easy,
    seed: 1,
    columns: columns,
    rows: rows.length,
    mines: [
      for (final row in rows)
        for (final unit in row.codeUnits) unit == 0x2A,
    ],
    dailyKey: dailyKey,
  );
}

/// A 7x7 sea used by many tests. `S` marks the ship (for the reader only).
///
/// ```
///    0 1 2 3 4 5 6
/// 0  . . . . . . *
/// 1  . . . . . . .
/// 2  * . . S . . .
/// 3  . . . S . . .
/// 4  . . . S . . *
/// 5  . . . . . . *
/// 6  * * . . . . .
/// ```
MineBoard smallBoard() => boardFrom([
  '......*',
  '.......',
  '*..S...',
  '...S...',
  '...S..*',
  '......*',
  '**.....',
]);

/// A 7x7 sea with seven mines in a loose ring. Eighteen safe cells are
/// still closed at the start and none of them touches open water with no
/// number, so sweeping one opens just that one.
///
/// ```
///    0 1 2 3 4 5 6
/// 0  . . . . . . .
/// 1  . * . . . * .
/// 2  . . . S . . .
/// 3  * . . S . . *
/// 4  . . . S . . .
/// 5  . * . . . * .
/// 6  . . . * . . .
/// ```
MineBoard ringBoard({String? dailyKey}) => boardFrom([
  '.......',
  '.*...*.',
  '...S...',
  '*..S..*',
  '...S...',
  '.*...*.',
  '...*...',
], dailyKey: dailyKey);

/// A 9x7 sea with a wall of mines down column 2. Behind it, columns 0 and
/// 1 are closed, and column 0 touches no mine at all (so it floods). The
/// top right corner is a safe cell boxed in by three mines.
///
/// ```
///    0 1 2 3 4 5 6 7 8
/// 0  . . * . . . . * .
/// 1  . . * . . . . * *
/// 2  . . * . S . . . .
/// 3  . . * . S . . . .
/// 4  . . * . S . . . .
/// 5  . . * . . . . . .
/// 6  . . * . . . . . .
/// ```
MineBoard wallBoard() => boardFrom([
  '..*....*.',
  '..*....**',
  '..*.S....',
  '..*.S....',
  '..*.S....',
  '..*......',
  '..*......',
]);

int cellAt(MineBoard board, int row, int column) =>
    row * board.columns + column;

List<int> minesOf(MineBoard board) => [
  for (var i = 0; i < board.cells; i++)
    if (board.mines[i]) i,
];

/// Closed water with no mine under it.
List<int> hiddenSafeCells(MineGame game) => [
  for (var i = 0; i < game.board.cells; i++)
    if (!game.board.mines[i] && !game.revealed[i]) i,
];

/// Mines that have no buoy yet.
List<int> unmarkedMines(MineGame game) => [
  for (var i = 0; i < game.board.cells; i++)
    if (game.board.mines[i] && !game.flagged[i]) i,
];
