import 'package:game_core/game_core.dart';

import 'difficulty.dart';
import 'mine_board.dart';
import 'mine_solver.dart';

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

  /// A board for [difficulty]. The ship and the water touching it are
  /// never mined. The generator keeps trying layouts until it has one that
  /// can be finished without guessing and does not start half-solved.
  static MineBoard generate(
    Difficulty difficulty, {
    required int seed,
    String? dailyKey,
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

  /// The board everyone gets on [date].
  static MineBoard daily(DateTime date) => generate(
    dailyDifficulty,
    seed: DailyPuzzle.seedFor(gameId, date),
    dailyKey: DailyPuzzle.dateKey(date),
  );
}
