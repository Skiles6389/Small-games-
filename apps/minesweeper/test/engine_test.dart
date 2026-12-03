import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/engine/difficulty.dart';
import 'package:minesweeper/engine/mine_board.dart';
import 'package:minesweeper/engine/mine_solver.dart';

import 'helpers.dart';

void main() {
  const seeds = [1, 2, 3, 7, 42, 99, 12345, 20261203, 0x7FFFFFFF];

  group('board sizes', () {
    test('Easy is 9x9 with 10 mines; all three fit a phone held upright', () {
      expect(Difficulty.easy.columns, 9);
      expect(Difficulty.easy.rows, 9);
      expect(Difficulty.easy.mines, 10);
      for (final d in Difficulty.values) {
        expect(d.columns.isOdd && d.rows.isOdd, isTrue, reason: 'a middle');
        expect(d.rows, greaterThanOrEqualTo(d.columns), reason: 'portrait');
        expect(d.columns, lessThanOrEqualTo(13), reason: 'tappable cells');
      }
      expect(Difficulty.medium.cells, greaterThan(Difficulty.easy.cells));
      expect(Difficulty.hard.cells, greaterThan(Difficulty.medium.cells));
      // Harder also means a denser field.
      double density(Difficulty d) => d.mines / d.cells;
      expect(density(Difficulty.medium), greaterThan(density(Difficulty.easy)));
      expect(density(Difficulty.hard), greaterThan(density(Difficulty.medium)));
    });
  });

  group('laying mines', () {
    for (final d in Difficulty.values) {
      test('${d.name}: the right size and exactly ${d.mines} mines', () {
        for (final seed in seeds) {
          final board = MineBoardGenerator.generate(d, seed: seed);
          expect(board.columns, d.columns);
          expect(board.rows, d.rows);
          expect(board.mines, hasLength(d.cells));
          expect(board.mineCount, d.mines, reason: 'seed $seed');
          expect(board.safeCount, d.cells - d.mines);
          expect(board.difficulty, d);
          expect(board.seed, seed);
          expect(board.isDaily, isFalse);
        }
      });

      test('${d.name}: the ship is in the middle, in clear water', () {
        for (final seed in seeds) {
          final board = MineBoardGenerator.generate(d, seed: seed);
          final middle = (d.rows ~/ 2) * d.columns + d.columns ~/ 2;
          expect(board.ship, [middle - d.columns, middle, middle + d.columns]);
          // No mine under the ship or touching it: the start is always safe.
          final zone = MineBoard.safeZone(d.columns, d.rows);
          expect(zone, hasLength(15));
          for (final cell in zone) {
            expect(board.mines[cell], isFalse, reason: 'seed $seed cell $cell');
          }
          for (final cell in board.ship) {
            expect(board.counts[cell], 0);
          }
          // So the game starts with (at least) that water already clear.
          expect(board.opening.toSet().containsAll(zone), isTrue);
          expect(board.opening.any((i) => board.mines[i]), isFalse);
        }
      });

      test('${d.name}: can be finished from the ship without guessing', () {
        for (final seed in seeds) {
          final board = MineBoardGenerator.generate(d, seed: seed);
          expect(board.noGuess, isTrue, reason: 'seed $seed');
          final result = MineSolver.solve(board, pairLogic: d.pairLogic);
          expect(result.solved, isTrue, reason: 'seed $seed');
          expect(result.cleared, board.safeCount);
        }
      });

      test('${d.name}: does not start half-solved', () {
        for (final seed in seeds) {
          final board = MineBoardGenerator.generate(d, seed: seed);
          expect(
            board.opening.length,
            lessThanOrEqualTo((board.safeCount * 0.45).floor()),
            reason: 'seed $seed',
          );
        }
      });
    }

    test('the same seed gives the same board, another seed another', () {
      final a = MineBoardGenerator.generate(Difficulty.medium, seed: 5);
      final b = MineBoardGenerator.generate(Difficulty.medium, seed: 5);
      final c = MineBoardGenerator.generate(Difficulty.medium, seed: 6);
      expect(a.mines, b.mines);
      expect(a.mines, isNot(c.mines));
    });

    test('Easy boards never need two numbers compared', () {
      expect(Difficulty.easy.pairLogic, isFalse);
      for (final seed in seeds) {
        final board = MineBoardGenerator.generate(Difficulty.easy, seed: seed);
        expect(MineSolver.solve(board, pairLogic: false).solved, isTrue);
      }
    });
  });

  group('numbers and open water', () {
    test('each cell counts the mines touching it', () {
      final board = smallBoard();
      expect(board.mineCount, 6);
      // Corners and edges have fewer neighbours.
      expect(board.neighbours[cellAt(board, 0, 0)], hasLength(3));
      expect(board.neighbours[cellAt(board, 0, 3)], hasLength(5));
      expect(board.neighbours[cellAt(board, 3, 3)], hasLength(8));
      expect(board.counts[cellAt(board, 1, 0)], 1);
      expect(board.counts[cellAt(board, 1, 5)], 1);
      expect(board.counts[cellAt(board, 5, 5)], 2);
      expect(board.counts[cellAt(board, 4, 5)], 2);
      expect(board.counts[cellAt(board, 5, 0)], 2);
      expect(board.counts[cellAt(board, 5, 1)], 2);
      expect(board.counts[cellAt(board, 6, 2)], 1);
      expect(board.counts[cellAt(board, 3, 3)], 0);
    });

    test('open water spreads until it meets numbers, never onto a mine', () {
      final board = smallBoard();
      final opened = board.flood([cellAt(board, 3, 3)]).toSet();
      // Every cell that touches no mine is connected here, so all of them
      // open, each with its ring of numbers.
      for (var i = 0; i < board.cells; i++) {
        if (board.mines[i]) {
          expect(opened.contains(i), isFalse);
        }
      }
      expect(opened.contains(cellAt(board, 1, 0)), isTrue, reason: 'a number');
      expect(opened.contains(cellAt(board, 0, 0)), isTrue);
      // The corner behind two mines is cut off: it only touches numbers.
      expect(board.counts[cellAt(board, 6, 6)], 1);
      expect(opened.contains(cellAt(board, 6, 6)), isFalse);
      expect(opened, hasLength(board.safeCount - 1));
    });

    test('a number opens alone; a buoy stops the spread', () {
      final board = smallBoard();
      expect(board.flood([cellAt(board, 1, 0)]), [cellAt(board, 1, 0)]);

      final wall = {for (var r = 0; r < 7; r++) cellAt(board, r, 2)};
      final opened = board.flood([
        cellAt(board, 3, 3),
      ], blocked: wall.contains).toSet();
      expect(opened.intersection(wall), isEmpty);
      expect(opened.any((i) => board.columnOf(i) < 2), isFalse);
    });

    test('the opening is the water that spreads from the ship', () {
      final board = smallBoard();
      expect(board.opening.toSet(), board.flood(board.ship).toSet());
      expect(board.opening.take(3), board.ship, reason: 'ship first');
    });

    test('distances count diagonal steps as one', () {
      final board = smallBoard();
      expect(board.distance(cellAt(board, 0, 0), cellAt(board, 3, 2)), 3);
      expect(board.distanceFromShip(cellAt(board, 3, 3)), 0);
      expect(board.distanceFromShip(cellAt(board, 0, 3)), 2);
      expect(board.distanceFromShip(cellAt(board, 6, 6)), 3);
    });
  });

  group('the solver', () {
    test('finishes a board that needs only one number at a time', () {
      final result = MineSolver.solve(smallBoard(), pairLogic: false);
      // The far corner is found by counting: one cell left, no mines left.
      expect(result.solved, isTrue);
    });

    test('finds a far corner by counting what is left', () {
      // The corner cell touches no number of its own, but once every mine
      // is known, whatever is still closed must be safe.
      final board = boardFrom([
        '.*.....',
        '**.....',
        '...S...',
        '...S...',
        '...S...',
        '.......',
        '.......',
      ]);
      expect(MineSolver.solve(board, pairLogic: false).solved, isTrue);
    });

    test('stops, rather than guess, at a true coin flip', () {
      // Two cells are walled in by four mines, and one of the two is a
      // mine itself. No number touches either, so nothing tells which.
      final board = boardFrom([
        '**.....',
        '.*.....',
        '**.S...',
        '...S...',
        '...S...',
        '.......',
        '.......',
      ]);
      for (final pairLogic in [false, true]) {
        final result = MineSolver.solve(board, pairLogic: pairLogic);
        expect(result.solved, isFalse);
        expect(result.cleared, board.safeCount - 1, reason: 'all but one');
      }
    });

    test('pair logic solves boards that single numbers can not', () {
      var found = false;
      for (var seed = 0; seed < 200 && !found; seed++) {
        final board = MineBoardGenerator.generate(Difficulty.hard, seed: seed);
        if (!MineSolver.solve(board, pairLogic: false).solved) {
          expect(MineSolver.solve(board, pairLogic: true).solved, isTrue);
          found = true;
        }
      }
      expect(found, isTrue, reason: 'Hard should sometimes need pairs');
    });
  });

  group('daily board', () {
    final day = DateTime(2026, 12, 3, 15);

    test('is the same for everyone on a day, and new the next day', () {
      final a = MineBoardGenerator.daily(day);
      final b = MineBoardGenerator.daily(DateTime(2026, 12, 3, 1));
      final next = MineBoardGenerator.daily(DateTime(2026, 12, 4));
      expect(a.mines, b.mines);
      expect(a.seed, b.seed);
      expect(a.dailyKey, '2026-12-03');
      expect(a.isDaily, isTrue);
      expect(a.difficulty, MineBoardGenerator.dailyDifficulty);
      expect(a.mineCount, MineBoardGenerator.dailyDifficulty.mines);
      expect(next.mines, isNot(a.mines));
      expect(next.dailyKey, '2026-12-04');
    });

    test('has its own seed, not the Sudoku one', () {
      expect(MineBoardGenerator.gameId, 'minesweeper');
      expect(
        MineBoardGenerator.daily(day).seed,
        DailyPuzzle.seedFor('minesweeper', day),
      );
      expect(
        DailyPuzzle.seedFor('minesweeper', day),
        isNot(DailyPuzzle.seedFor('sudoku', day)),
      );
    });

    test('is pinned (same on phones and the web)', () {
      // If this changes, players on different devices (or on yesterday's
      // version) would get different "daily" boards. Only change it on
      // purpose.
      final board = MineBoardGenerator.daily(DateTime(2026, 12, 3));
      final mines = [
        for (var i = 0; i < board.cells; i++)
          if (board.mines[i]) i,
      ];
      expect(mines.join(','), pinnedDailyMines);
      expect(board.noGuess, isTrue);
    });
  });

  group('saving a board', () {
    test('round trip', () {
      final board = MineBoardGenerator.daily(DateTime(2026, 12, 3));
      final copy = MineBoard.fromJson(board.toJson());
      expect(copy.mines, board.mines);
      expect(copy.columns, board.columns);
      expect(copy.rows, board.rows);
      expect(copy.seed, board.seed);
      expect(copy.dailyKey, board.dailyKey);
      expect(copy.difficulty, board.difficulty);
      expect(copy.noGuess, board.noGuess);
      expect(copy.opening, board.opening);
    });

    test('damaged boards are refused', () {
      final json = smallBoard().toJson();
      expect(
        () => MineBoard.fromJson({...json, 'mines': '0101'}),
        throwsFormatException,
      );
      expect(
        () => MineBoard.fromJson({...json, 'columns': 6}),
        throwsFormatException,
      );
      // A mine under the ship can not be a real board.
      final mined = (json['mines'] as String).split('');
      mined[cellAt(smallBoard(), 3, 3)] = '1';
      expect(
        () => MineBoard.fromJson({...json, 'mines': mined.join()}),
        throwsFormatException,
      );
    });
  });
}

/// The mines of the daily board for 3 December 2026.
const pinnedDailyMines =
    '12,17,23,37,41,44,53,54,66,73,75,96,97,107,108,111,114,115,121,126,136,'
    '140,148,151';
