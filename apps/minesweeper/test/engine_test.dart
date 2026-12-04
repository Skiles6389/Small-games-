import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/engine/difficulty.dart';
import 'package:minesweeper/engine/mine_board.dart';
import 'package:minesweeper/engine/mine_solver.dart';
import 'package:minesweeper/engine/sea_grid.dart';

import 'helpers.dart';

void main() {
  const seeds = [1, 2, 3, 7, 42, 99, 12345, 20261203, 0x7FFFFFFF];

  group('board sizes', () {
    double density(Difficulty d) => d.mines / d.cells;

    test('Easy is 9x9 with 10 mines; the first three fit a phone held '
        'upright', () {
      expect(Difficulty.easy.columns, 9);
      expect(Difficulty.easy.rows, 9);
      expect(Difficulty.easy.mines, 10);
      for (final d in Difficulty.values) {
        expect(d.columns.isOdd && d.rows.isOdd, isTrue, reason: 'a middle');
        expect(d.rows, greaterThanOrEqualTo(d.columns), reason: 'portrait');
      }
      for (final d in [Difficulty.easy, Difficulty.medium, Difficulty.hard]) {
        expect(d.columns, lessThanOrEqualTo(13), reason: 'tappable cells');
      }
      expect(Difficulty.medium.cells, greaterThan(Difficulty.easy.cells));
      expect(Difficulty.hard.cells, greaterThan(Difficulty.medium.cells));
      // Harder also means a denser field.
      expect(density(Difficulty.medium), greaterThan(density(Difficulty.easy)));
      expect(density(Difficulty.hard), greaterThan(density(Difficulty.medium)));
    });

    test('Expert is 17x29 with 99 mines, Admiral 25x39 with 200: far bigger '
        'than Hard, and one cell in five a mine', () {
      expect(Difficulty.values.map((d) => d.name), [
        'easy',
        'medium',
        'hard',
        'expert',
        'admiral',
      ]);
      const expert = Difficulty.expert;
      const admiral = Difficulty.admiral;
      expect((expert.columns, expert.rows, expert.mines), (17, 29, 99));
      expect((admiral.columns, admiral.rows, admiral.mines), (25, 39, 200));
      expect(expert.cells, greaterThan(Difficulty.hard.cells * 2));
      expect(admiral.cells, greaterThan(Difficulty.hard.cells * 4));
      expect(admiral.cells, greaterThan(expert.cells * 1.9));
      // The classic expert board is 99 mines in 480 cells: 20.6 in 100.
      expect(density(expert), closeTo(0.206, 0.01));
      expect(density(admiral), closeTo(0.206, 0.01));
      expect(density(expert), greaterThan(density(Difficulty.hard)));
      expect(density(admiral), greaterThanOrEqualTo(density(expert)));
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

  group('the big boards', () {
    const big = [Difficulty.expert, Difficulty.admiral];

    String fingerprint(Difficulty d, Iterable<int> seeds) => [
      for (final seed in seeds)
        MineBoardGenerator.generate(
          d,
          seed: seed,
        ).mines.map((m) => m ? '1' : '0').join(),
    ].join('|');

    test('Easy, Medium and Hard boards are the ones they always were', () {
      // (Worked out with the generator as it was before Expert and
      // Admiral. The daily board is a Medium one: it must not change.)
      final seeds = [for (var k = 1; k <= 60; k++) k * 7919];
      String withNote(Difficulty d) => [
        for (final seed in seeds)
          () {
            final board = MineBoardGenerator.generate(d, seed: seed);
            return '${board.mines.map((m) => m ? 1 : 0).join()}'
                '${board.noGuess}';
          }(),
      ].join('|');
      expect(stableHash(withNote(Difficulty.easy)), 1314910933);
      expect(stableHash(withNote(Difficulty.medium)), 2369762473);
      expect(stableHash(withNote(Difficulty.hard)), 3765590443);
    });

    for (final d in big) {
      test('${d.name}: sixty boards in a row need no guess, and each took '
          'only a few mines moved', () {
        var moved = 0;
        for (var k = 1; k <= 60; k++) {
          final report = MineBoardGenerator.generateWithReport(
            d,
            seed: k * 104729,
          );
          final board = report.board;
          expect(board.noGuess, isTrue, reason: 'seed $k');
          expect(
            MineSolver.solve(board, pairLogic: d.pairLogic).solved,
            isTrue,
            reason: 'seed $k',
          );
          expect(board.mineCount, d.mines, reason: 'seed $k');
          for (final cell in MineBoard.safeZone(d.columns, d.rows)) {
            expect(board.mines[cell], isFalse, reason: 'seed $k');
          }
          expect(
            report.layouts,
            lessThanOrEqualTo(MineBoardGenerator.maxReworkedLayouts),
          );
          expect(
            report.passes,
            lessThanOrEqualTo(MineBoardGenerator.maxPasses),
          );
          moved += report.minesMoved;
        }
        // The mines stay where chance put them, all but a handful: on
        // average fewer than one in ten is moved.
        expect(moved / 60, lessThan(d.mines / 10));
      });

      test('${d.name}: the mines are spread evenly, not swept to the '
          'edges', () {
        // Mines per cell in the inner and in the outer half of the sea
        // (by distance from the ship), over thirty boards.
        var inner = 0, innerCells = 0, outer = 0, outerCells = 0;
        for (var k = 1; k <= 30; k++) {
          final board = MineBoardGenerator.generate(d, seed: k * 31337);
          var farthest = 0;
          for (var i = 0; i < board.cells; i++) {
            if (board.distanceFromShip(i) > farthest) {
              farthest = board.distanceFromShip(i);
            }
          }
          final safe = MineBoard.safeZone(d.columns, d.rows);
          for (var i = 0; i < board.cells; i++) {
            if (safe.contains(i)) continue;
            if (board.distanceFromShip(i) * 2 <= farthest) {
              innerCells++;
              if (board.mines[i]) inner++;
            } else {
              outerCells++;
              if (board.mines[i]) outer++;
            }
          }
        }
        final overall = d.mines / (d.cells - 15);
        expect(inner / innerCells, closeTo(overall, 0.02));
        expect(outer / outerCells, closeTo(overall, 0.02));
      });

      test('${d.name}: laying the mines takes a moment, not seconds', () {
        // About a thousandth of a second each on a phone; a hundred times
        // that would still not be noticed, and is the limit here so that
        // a busy test machine does not fail it.
        final watch = Stopwatch()..start();
        for (var k = 1; k <= 20; k++) {
          MineBoardGenerator.generate(d, seed: k * 7);
        }
        expect(watch.elapsedMilliseconds / 20, lessThan(100));
      });

      test('${d.name}: made in steps, it is the same board', () async {
        final before = MineBoardGenerator.stepBudget;
        addTearDown(() => MineBoardGenerator.stepBudget = before);
        // No time at all: it stops for a frame after every pass.
        MineBoardGenerator.stepBudget = Duration.zero;
        for (final seed in seeds) {
          final inSteps = await MineBoardGenerator.generateInSteps(
            d,
            seed: seed,
          );
          final atOnce = MineBoardGenerator.generate(d, seed: seed);
          expect(inSteps.mines, atOnce.mines, reason: 'seed $seed');
          expect(inSteps.noGuess, isTrue);
          expect(inSteps.seed, seed);
        }
      });
    }

    test('a board is handed out only after a pass that moved no mine', () {
      // Moving a mine changes the numbers round it, so what the solver
      // worked out before may no longer follow. For these seeds it did
      // not: the pass after the first still had mines to move. Only a
      // pass that moves none proves that the board needs no guess.
      for (final (d, seed) in const [
        (Difficulty.expert, 50),
        (Difficulty.admiral, 4),
        (Difficulty.admiral, 64),
        (Difficulty.admiral, 82),
      ]) {
        final report = MineBoardGenerator.generateWithReport(d, seed: seed);
        expect(report.passes, greaterThanOrEqualTo(3), reason: '$d $seed');
        expect(report.board.noGuess, isTrue);
        expect(
          MineSolver.solve(report.board, pairLogic: d.pairLogic).solved,
          isTrue,
          reason: '$d $seed',
        );
      }
    });

    test('are pinned (same on phones and the web)', () {
      expect(stableHash(fingerprint(Difficulty.expert, seeds)), pinnedExpert);
      expect(stableHash(fingerprint(Difficulty.admiral, seeds)), pinnedAdmiral);
    });

    test('the same seed gives the same board, another seed another', () {
      for (final d in big) {
        final a = MineBoardGenerator.generate(d, seed: 5);
        final b = MineBoardGenerator.generate(d, seed: 5);
        final c = MineBoardGenerator.generate(d, seed: 6);
        expect(a.mines, b.mines);
        expect(a.mines, isNot(c.mines));
      }
    });

    test('the daily board is still a Medium one', () {
      expect(MineBoardGenerator.dailyDifficulty, Difficulty.medium);
      expect(Difficulty.medium.reworked, isFalse);
    });
  });

  group('the solver at work', () {
    test('moving a mine it knows nothing about keeps its numbers right', () {
      const d = Difficulty.expert;
      final board = MineBoardGenerator.generate(d, seed: 3);
      final grid = SeaGrid(d.columns, d.rows);
      final mines = List<bool>.of(board.mines);
      final reasoning = MineReasoning(
        grid,
        mines,
        start: board.ship,
        pairLogic: true,
      );
      // Before it has reasoned at all, only the opening is known.
      final from = [
        for (var i = 0; i < grid.cells; i++)
          if (mines[i] && reasoning.isUnknown(i)) i,
      ].last;
      final to = [
        for (var i = 0; i < grid.cells; i++)
          if (!mines[i] && reasoning.isUnknown(i)) i,
      ].last;
      reasoning.moveMine(from, to);
      expect(mines[from], isFalse);
      expect(mines[to], isTrue);
      final fresh = MineBoard(
        difficulty: d,
        seed: 0,
        columns: d.columns,
        rows: d.rows,
        mines: mines,
      );
      expect(reasoning.counts, fresh.counts);
      expect(reasoning.mineCount, d.mines);
      // And it never opens a mine or marks clear water, wherever it gets.
      reasoning.run();
      for (var i = 0; i < grid.cells; i++) {
        if (reasoning.open[i] == 1) expect(mines[i], isFalse);
        if (reasoning.marked[i] == 1) expect(mines[i], isTrue);
      }
    });

    test('every cell touches the cells around it, and no others', () {
      final grid = SeaGrid(5, 7);
      expect(identical(grid, SeaGrid(5, 7)), isTrue, reason: 'made once');
      expect(grid.neighbours[0], [1, 5, 6]);
      expect(grid.neighbours[12], [6, 7, 8, 11, 13, 16, 17, 18]);
      expect(grid.near[0], [1, 2, 5, 6, 7, 10, 11, 12]);
      expect(grid.near[17], hasLength(24));
      for (var i = 0; i < grid.cells; i++) {
        for (final n in grid.neighbours[i]) {
          expect(grid.neighbours[n], contains(i));
          expect(grid.near[i], contains(n));
        }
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
// The Expert and Admiral boards for the test seeds, as one number each.
const pinnedExpert = 3763276708;
const pinnedAdmiral = 579673143;

const pinnedDailyMines =
    '12,17,23,37,41,44,53,54,66,73,75,96,97,107,108,111,114,115,121,126,136,'
    '140,148,151';
