import 'package:game_core/game_core.dart';

import 'difficulty.dart';
import 'mine_board.dart';
import 'mine_solver.dart';
import 'sea_grid.dart';

/// How a board came to be (see [MineBoardGenerator.generateWithReport]).
class GenerationReport {
  const GenerationReport({
    required this.board,
    required this.layouts,
    required this.passes,
    required this.minesMoved,
  });

  final MineBoard board;

  /// Random layouts tried, the one that was kept included.
  final int layouts;

  /// Times the solver played the kept layout through from the ship.
  final int passes;

  /// Mines moved, in every layout tried, to take a guess away.
  final int minesMoved;
}

/// Lays the mines.
///
/// The same seed always gives the same board, on every phone and in every
/// browser, which is what makes the daily board the same for everyone.
class MineBoardGenerator {
  const MineBoardGenerator._();

  /// Used for save slots, stats, streaks and the daily seed.
  static const gameId = 'minesweeper';

  /// The size of the daily board.
  static const dailyDifficulty = Difficulty.medium;

  /// How many layouts to try before settling for the best one found.
  static const maxAttempts = 400;

  /// The most water that may already be clear around the ship at the
  /// start, as a share of all safe water. Without a limit, most of a
  /// small board would be open before the first move.
  static const maxOpeningShare = 0.4;

  /// How many random layouts of a big sea to rework before settling for
  /// the last one. (The first is nearly always enough.)
  static const maxReworkedLayouts = 12;

  /// How many times a layout may be played through, moving mines out of
  /// the way of each guess, before it is given up for another.
  static const maxPasses = 40;

  /// A board for [difficulty]. The ship and the water touching it are
  /// never mined. The generator keeps trying layouts until it has one that
  /// can be finished without guessing and does not start half-solved.
  static MineBoard generate(
    Difficulty difficulty, {
    required int seed,
    String? dailyKey,
  }) => generateWithReport(difficulty, seed: seed, dailyKey: dailyKey).board;

  /// [generate], with a note of how much work it took.
  static GenerationReport generateWithReport(
    Difficulty difficulty, {
    required int seed,
    String? dailyKey,
  }) {
    if (difficulty.reworked) {
      return _rework(difficulty, seed: seed, dailyKey: dailyKey);
    }
    var layouts = 0;
    final board = _retry(
      difficulty,
      seed: seed,
      dailyKey: dailyKey,
      onLayout: () => layouts++,
    );
    return GenerationReport(
      board: board,
      layouts: layouts,
      passes: 1,
      minesMoved: 0,
    );
  }

  /// Lays the mines at random, again and again, until a layout needs no
  /// guess. (How Easy, Medium and Hard boards are made. It must not
  /// change: the daily board comes from here, and has to stay the same
  /// for everyone.)
  static MineBoard _retry(
    Difficulty difficulty, {
    required int seed,
    required String? dailyKey,
    required void Function() onLayout,
  }) {
    final columns = difficulty.columns;
    final rows = difficulty.rows;
    final safe = MineBoard.safeZone(columns, rows);
    final spots = [
      for (var i = 0; i < columns * rows; i++)
        if (!safe.contains(i)) i,
    ];
    final maxOpening = ((columns * rows - difficulty.mines) * maxOpeningShare)
        .floor();

    // The best layout so far that misses one of the two wishes: one that
    // needs no guess but starts too open beats any that needs a guess.
    MineBoard? best;
    var bestScore = -1;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      onLayout();
      final random = SeededRandom(stableHash('$seed/$attempt'));
      final order = List<int>.of(spots);
      random.shuffle(order);
      final mines = List<bool>.filled(columns * rows, false);
      for (final i in order.take(difficulty.mines)) {
        mines[i] = true;
      }
      MineBoard build({required bool noGuess}) => MineBoard(
        difficulty: difficulty,
        seed: seed,
        columns: columns,
        rows: rows,
        mines: mines,
        dailyKey: dailyKey,
        noGuess: noGuess,
      );
      final candidate = build(noGuess: true);
      final result = MineSolver.solve(
        candidate,
        pairLogic: difficulty.pairLogic,
      );
      if (result.solved) {
        if (candidate.opening.length <= maxOpening) return candidate;
        final score = 100000 - candidate.opening.length;
        if (score > bestScore) {
          bestScore = score;
          best = candidate;
        }
      } else if (result.cleared > bestScore) {
        bestScore = result.cleared;
        best = build(noGuess: false);
      }
    }
    return best!;
  }

  /// See [_Rework].
  static GenerationReport _rework(
    Difficulty difficulty, {
    required int seed,
    required String? dailyKey,
  }) {
    final work = _Rework(difficulty, seed: seed, dailyKey: dailyKey);
    while (true) {
      final done = work.pass();
      if (done != null) return done;
    }
  }

  /// How long [generateInSteps] may work before it lets the screen draw
  /// a frame. (Tests set it to see the pauses, or to rule them out.)
  static Duration stepBudget = const Duration(milliseconds: 8);

  /// The same board as [generate], made without ever holding the screen
  /// up: after every [stepBudget] of work it stops for a moment so that a
  /// frame can be drawn. A big sea takes about a thousandth of a second
  /// on most phones, well inside the budget, so there is normally no stop
  /// at all; the rule is there for a slow phone and an unlucky seed.
  static Future<MineBoard> generateInSteps(
    Difficulty difficulty, {
    required int seed,
    String? dailyKey,
  }) async {
    if (!difficulty.reworked) {
      return generate(difficulty, seed: seed, dailyKey: dailyKey);
    }
    final work = _Rework(difficulty, seed: seed, dailyKey: dailyKey);
    final watch = Stopwatch()..start();
    while (true) {
      final done = work.pass();
      if (done != null) return done.board;
      if (watch.elapsed >= stepBudget) {
        await Future<void>.delayed(Duration.zero);
        watch.reset();
      }
    }
  }

  /// The solver is stuck. Picks a number at the edge of the clear water
  /// and makes the unknown cells round it all mines or all clear,
  /// whichever takes fewer swaps with cells elsewhere. Returns how many
  /// mines it moved (0 if it could do nothing).
  static int _takeAwayAGuess(MineReasoning reasoning, SeededRandom random) {
    final grid = reasoning.grid;
    final mines = reasoning.mines;
    final frontier = [
      for (var i = 0; i < grid.cells; i++)
        if (reasoning.isFrontier(i)) i,
    ];
    if (frontier.isEmpty) return _openAWall(reasoning, random);
    final number = frontier[random.nextInt(frontier.length)];
    final around = reasoning.unknownAround(number);
    final full = [
      for (final c in around)
        if (mines[c]) c,
    ];
    final empty = [
      for (final c in around)
        if (!mines[c]) c,
    ];

    // Cells to swap with: first the ones no number can see yet (moving a
    // mine there changes nothing the solver has read), then the rest.
    final hidden = <int>[];
    final seen = <int>[];
    for (var i = 0; i < grid.cells; i++) {
      if (!reasoning.isUnknown(i) || around.contains(i)) continue;
      final nextToClear = grid.neighbours[i].any((n) => reasoning.open[n] == 1);
      (nextToClear ? seen : hidden).add(i);
    }
    random.shuffle(hidden);
    random.shuffle(seen);
    final toFill = <int>[];
    final toEmpty = <int>[];
    for (final c in hidden.followedBy(seen)) {
      (mines[c] ? toEmpty : toFill).add(c);
      if (toFill.length == full.length) {
        // Empty the cells round the number.
        for (var k = 0; k < full.length; k++) {
          reasoning.moveMine(full[k], toFill[k]);
        }
        return full.length;
      }
      if (toEmpty.length == empty.length) {
        // Fill them.
        for (var k = 0; k < empty.length; k++) {
          reasoning.moveMine(toEmpty[k], empty[k]);
        }
        return empty.length;
      }
    }
    return 0;
  }

  /// The water the solver has not reached lies behind a wall of mines it
  /// has marked: no number touches it. Takes one mine out of the wall and
  /// lays it somewhere behind. (The solver's marks no longer hold after
  /// that, so this ends the pass.)
  static int _openAWall(MineReasoning reasoning, SeededRandom random) {
    final grid = reasoning.grid;
    final mines = reasoning.mines;
    final wall = <int>[];
    final behind = <int>[];
    for (var i = 0; i < grid.cells; i++) {
      if (reasoning.isUnknown(i)) {
        if (!mines[i]) behind.add(i);
      } else if (reasoning.marked[i] == 1 &&
          grid.neighbours[i].any(reasoning.isUnknown)) {
        wall.add(i);
      }
    }
    if (wall.isEmpty || behind.isEmpty) return 0;
    mines[wall[random.nextInt(wall.length)]] = false;
    mines[behind[random.nextInt(behind.length)]] = true;
    return -1;
  }

  /// The board everyone gets on [date].
  static MineBoard daily(DateTime date) => generate(
    dailyDifficulty,
    seed: DailyPuzzle.seedFor(gameId, date),
    dailyKey: DailyPuzzle.dateKey(date),
  );
}

/// Makes a big board that needs no guessing.
///
/// It lays the mines at random, then plays the layout through with the
/// solver. Wherever the solver is stuck (a player would have to guess
/// there), the cells round one of the numbers at the edge of the clear
/// water are either emptied of mines or filled with them, and the mines
/// are swapped with cells further out, in water nobody has a number for
/// yet. That number then says all there is to say, and the solver gets
/// on. The number of mines never changes.
///
/// Moving a mine changes the numbers next to it, so something worked out
/// earlier may no longer follow. The layout is therefore played through
/// again from the ship, until a whole pass needs no mine moved: that pass
/// is the proof that the board needs no guess.
///
/// (This is how Simon Tatham's Mines makes its boards. Laying mines at
/// random until a layout happens to need no guess, as the smaller boards
/// do, would take all day on a sea this size.)
///
/// The work is cut into passes ([pass]) so that it can be spread over
/// several frames. It is capped: after
/// [MineBoardGenerator.maxReworkedLayouts] layouts of
/// [MineBoardGenerator.maxPasses] passes each it hands out what it has.
class _Rework {
  _Rework(this.difficulty, {required this.seed, required this.dailyKey})
    : grid = SeaGrid(difficulty.columns, difficulty.rows),
      ship = MineBoard.shipCells(difficulty.columns, difficulty.rows) {
    final safe = MineBoard.safeZone(difficulty.columns, difficulty.rows);
    _spots = [
      for (var i = 0; i < grid.cells; i++)
        if (!safe.contains(i)) i,
    ];
  }

  final Difficulty difficulty;
  final int seed;
  final String? dailyKey;
  final SeaGrid grid;
  final List<int> ship;
  late final List<int> _spots;

  int _layout = -1;
  int _pass = 0;
  int _minesMoved = 0;
  late SeededRandom _random;
  List<bool> _mines = const [];

  void _nextLayout() {
    _layout++;
    _pass = 0;
    _random = SeededRandom(stableHash('$seed/$_layout'));
    final order = List<int>.of(_spots);
    _random.shuffle(order);
    _mines = List<bool>.filled(grid.cells, false);
    for (final i in order.take(difficulty.mines)) {
      _mines[i] = true;
    }
  }

  GenerationReport _report({required bool noGuess}) => GenerationReport(
    board: MineBoard(
      difficulty: difficulty,
      seed: seed,
      columns: difficulty.columns,
      rows: difficulty.rows,
      mines: _mines,
      dailyKey: dailyKey,
      noGuess: noGuess,
    ),
    layouts: _layout + 1,
    passes: _pass,
    minesMoved: _minesMoved,
  );

  /// Plays the layout through once more. Returns the board when it is
  /// finished, and null while there is more to do.
  GenerationReport? pass() {
    if (_layout < 0) _nextLayout();
    _pass++;
    final reasoning = MineReasoning(
      grid,
      _mines,
      start: ship,
      pairLogic: difficulty.pairLogic,
    )..run();
    var moved = 0;
    while (!reasoning.solved) {
      final step = MineBoardGenerator._takeAwayAGuess(reasoning, _random);
      if (step == 0) break;
      moved += step.abs();
      // (Below zero: a marked mine was moved, so the pass starts over.)
      if (step < 0) break;
      reasoning.run();
    }
    _minesMoved += moved;
    if (reasoning.solved && moved == 0) return _report(noGuess: true);
    // Stuck for good (say, two cells and one mine in a far corner), or
    // going round in circles: start again from another layout.
    final hopeless = !reasoning.solved && moved == 0;
    if (hopeless || _pass >= MineBoardGenerator.maxPasses) {
      if (_layout + 1 >= MineBoardGenerator.maxReworkedLayouts) {
        return _report(noGuess: false);
      }
      _nextLayout();
    }
    return null;
  }
}
