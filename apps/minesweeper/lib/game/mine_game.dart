import '../engine/mine_board.dart';

/// What one move changed, so the screen can animate it.
class MoveResult {
  const MoveResult({
    this.opened = const [],
    this.hitMines = const [],
    this.origin,
  });

  static const none = MoveResult();

  /// Cells that became clear water, in the order the water opened.
  final List<int> opened;

  /// Mines the move set off (empty unless the game was just lost).
  final List<int> hitMines;

  /// The cell the move started from.
  final int? origin;

  bool get changed => opened.isNotEmpty || hitMines.isNotEmpty;
  bool get exploded => hitMines.isNotEmpty;
}

/// The rules and state of a game in progress. Plain Dart (no Flutter), so it
/// is easy to unit test.
///
/// The player's ship sits in the middle of a minefield. The aim is to find
/// every mine so the ship is safe. The game is won as soon as either
///
/// * every mine carries a buoy and no buoy is in the wrong place, or
/// * every safe cell has been cleared.
///
/// Opening a mine loses the game (the whole field goes up). One extra life
/// per board undoes that and marks the mine with a buoy.
class MineGame {
  MineGame(this.board)
    : revealed = List<bool>.filled(board.cells, false),
      flagged = List<bool>.filled(board.cells, false) {
    _openStartingWater();
  }

  final MineBoard board;

  /// Clear water (the ship's cells count as clear from the start).
  final List<bool> revealed;

  /// Cells the player marked with a buoy.
  final List<bool> flagged;

  int elapsedSeconds = 0;

  /// Sonar scans (hints) used.
  int hintsUsed = 0;

  /// How many extra lives one attempt at a board may use.
  static const maxExtraLives = 1;

  /// Extra lives used so far.
  int extraLivesUsed = 0;

  /// The mines the losing move set off. Empty while the game is going.
  List<int> exploded = const [];

  bool _won = false;

  int get mineCount => board.mineCount;

  /// Buoys on the board, right or wrong.
  int get flagCount => flagged.where((f) => f).length;

  /// True after a mine went off, until an extra life or a restart.
  bool get isLost => exploded.isNotEmpty;

  bool get isWon => _won;
  bool get isOver => isLost || isWon;

  /// True if the game is lost and this board's extra life is unused.
  bool get canUseExtraLife => isLost && extraLivesUsed < maxExtraLives;

  bool isShip(int i) => board.isShip(i);
  bool isMine(int i) => board.mines[i];

  /// A buoy on water with no mine under it.
  bool isWrongFlag(int i) => flagged[i] && !board.mines[i];

  /// The number a cleared cell shows (0 shows nothing).
  int numberAt(int i) => board.counts[i];

  /// Buoys touching cell [i].
  int flagsAround(int i) => board.neighbours[i].where((n) => flagged[n]).length;

  /// True once the player has put out as many buoys as there are mines.
  bool get outOfBuoys => flagCount >= mineCount;

  bool get _everySafeCellCleared {
    for (var i = 0; i < board.cells; i++) {
      if (!board.mines[i] && !revealed[i]) return false;
    }
    return true;
  }

  bool get _everyMineMarkedExactly {
    for (var i = 0; i < board.cells; i++) {
      if (board.mines[i] != flagged[i]) return false;
    }
    return true;
  }

  // ---- Moves --------------------------------------------------------------

  /// Sweeps cell [i]: clears it and, if no mine touches it, the open water
  /// around it. A mine loses the game. Buoys and clear cells are left
  /// alone.
  MoveResult reveal(int i) {
    if (isOver || revealed[i] || flagged[i]) return MoveResult.none;
    return _open([i], origin: i);
  }

  /// "Chording": on a cleared number that already has that many buoys
  /// around it, sweeps all its other neighbours at once. If a buoy is in
  /// the wrong place this sets off the mine it should have been on.
  MoveResult chord(int i) {
    if (isOver || !revealed[i] || isShip(i)) return MoveResult.none;
    final number = numberAt(i);
    if (number == 0 || flagsAround(i) != number) return MoveResult.none;
    final targets = [
      for (final n in board.neighbours[i])
        if (!revealed[n] && !flagged[n]) n,
    ];
    if (targets.isEmpty) return MoveResult.none;
    return _open(targets, origin: i);
  }

  /// Drops a buoy on cell [i], or lifts the one that is there. Returns
  /// false if nothing changed: the cell is already clear, the game is over,
  /// or every buoy is already out (there are exactly as many as mines).
  bool toggleFlag(int i) {
    if (isOver || revealed[i]) return false;
    if (!flagged[i] && outOfBuoys) return false;
    flagged[i] = !flagged[i];
    _checkWon();
    return true;
  }

  /// The cell a sonar scan (hint) would clear: closed safe water, as close
  /// to water that is already clear, and to the ship, as possible. Null if
  /// there is none.
  int? hintTarget() {
    if (isOver) return null;
    int? best;
    var bestScore = 1 << 30;
    for (var i = 0; i < board.cells; i++) {
      if (board.mines[i] || revealed[i]) continue;
      final touchesClear = board.neighbours[i].any((n) => revealed[n]);
      // A cell under a wrong buoy is the last resort.
      final score =
          (flagged[i] ? 100000 : 0) +
          (touchesClear ? 0 : 1000) +
          board.distanceFromShip(i) * 10 +
          // Prefer cells that open a wide area (they touch no mine).
          (board.counts[i] == 0 ? 0 : 1);
      if (score < bestScore) {
        bestScore = score;
        best = i;
      }
    }
    return best;
  }

  /// Clears safe cell [i] as a hint (see [hintTarget]). A wrong buoy on it
  /// is lifted first.
  MoveResult revealHint(int i) {
    if (isOver || revealed[i] || board.mines[i]) return MoveResult.none;
    flagged[i] = false;
    hintsUsed++;
    return _open([i], origin: i);
  }

  /// Uses the extra life after a mine went off: the ship is repaired, the
  /// mine (or mines) that went off get a buoy, and the same board carries
  /// on. Only one per attempt. Returns true if it was used.
  bool useExtraLife() {
    if (!canUseExtraLife) return false;
    for (final mine in exploded) {
      flagged[mine] = true;
    }
    exploded = const [];
    extraLivesUsed++;
    _checkWon();
    return true;
  }

  /// Back to the start of the same board: only the water around the ship
  /// is clear, no buoys, and the clock, scans and extra life are reset.
  void restart() {
    revealed.fillRange(0, revealed.length, false);
    flagged.fillRange(0, flagged.length, false);
    exploded = const [];
    elapsedSeconds = 0;
    hintsUsed = 0;
    extraLivesUsed = 0;
    _won = false;
    _openStartingWater();
  }

  void _openStartingWater() {
    for (final i in board.opening) {
      revealed[i] = true;
    }
    _checkWon();
  }

  MoveResult _open(List<int> starts, {required int origin}) {
    final hit = [
      for (final s in starts)
        if (board.mines[s]) s,
    ];
    final safeStarts = [
      for (final s in starts)
        if (!board.mines[s]) s,
    ];
    final opened = <int>[];
    for (final i in board.flood(
      safeStarts,
      blocked: (n) => flagged[n] || revealed[n],
    )) {
      if (!revealed[i] && !flagged[i]) {
        revealed[i] = true;
        opened.add(i);
      }
    }
    if (hit.isNotEmpty) {
      exploded = List.unmodifiable(hit);
    } else {
      _checkWon();
    }
    return MoveResult(opened: opened, hitMines: hit, origin: origin);
  }

  /// Ends the game as won if either winning condition holds. On a win the
  /// board is tidied up: every mine gets its buoy and the rest is cleared.
  void _checkWon() {
    if (_won || isLost) return;
    if (!_everySafeCellCleared && !_everyMineMarkedExactly) return;
    _won = true;
    for (var i = 0; i < board.cells; i++) {
      flagged[i] = board.mines[i];
      revealed[i] = !board.mines[i];
    }
  }

  // ---- Saving -------------------------------------------------------------

  static String _bits(List<bool> list) =>
      [for (final b in list) b ? '1' : '0'].join();

  Map<String, dynamic> toJson() => {
    'version': 1,
    'board': board.toJson(),
    'revealed': _bits(revealed),
    'flagged': _bits(flagged),
    'elapsed': elapsedSeconds,
    'hints': hintsUsed,
    'lives': extraLivesUsed,
    'exploded': exploded,
    'won': _won,
  };

  /// Restores a saved game. Returns null if the data is missing or damaged.
  static MineGame? fromJson(Map<String, dynamic>? json) {
    if (json == null || json['version'] != 1) return null;
    try {
      final game = MineGame(
        MineBoard.fromJson(json['board'] as Map<String, dynamic>),
      );
      final cells = game.board.cells;
      final revealed = json['revealed'] as String;
      final flagged = json['flagged'] as String;
      if (revealed.length != cells || flagged.length != cells) return null;
      for (var i = 0; i < cells; i++) {
        final open = revealed.codeUnitAt(i) == 0x31;
        final buoy = flagged.codeUnitAt(i) == 0x31;
        // The starting water is always clear, and a cell is never both.
        if (open && game.board.mines[i]) return null;
        if (open && buoy) return null;
        game.revealed[i] = open || game.revealed[i];
        game.flagged[i] = buoy && !game.revealed[i];
      }
      game.elapsedSeconds = json['elapsed'] as int;
      game.hintsUsed = json['hints'] as int;
      game.extraLivesUsed = json['lives'] as int;
      final exploded = (json['exploded'] as List).cast<int>();
      if (exploded.any((i) => i < 0 || i >= cells || !game.board.mines[i])) {
        return null;
      }
      game.exploded = List.unmodifiable(exploded);
      game._won = false;
      if (!game.isLost) game._checkWon();
      return game;
    } on Object {
      return null;
    }
  }
}
