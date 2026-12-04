import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/engine/difficulty.dart';
import 'package:minesweeper/engine/mine_board.dart';
import 'package:minesweeper/game/game_controller.dart';
import 'package:minesweeper/game/mine_game.dart';
import 'package:minesweeper/sounds.dart';

import 'helpers.dart';

void main() {
  group('MineGame: the start', () {
    test('the ship and the water around it are already clear', () {
      final board = ringBoard();
      final game = MineGame(board);
      for (final cell in MineBoard.safeZone(7, 7)) {
        expect(game.revealed[cell], isTrue);
      }
      for (final cell in board.ship) {
        expect(game.isShip(cell), isTrue);
        expect(game.numberAt(cell), 0);
      }
      expect({
        for (var i = 0; i < board.cells; i++)
          if (game.revealed[i]) i,
      }, board.opening.toSet());
      expect(hiddenSafeCells(game), hasLength(18));
      expect(game.flagCount, 0);
      expect(game.mineCount, 7);
      expect(game.isWon, isFalse);
      expect(game.isLost, isFalse);
      expect(game.isOver, isFalse);
      expect(game.canUseExtraLife, isFalse);
    });

    test('there is no unlucky first move: nothing near the ship is mined', () {
      for (final d in Difficulty.values) {
        final game = MineGame(MineBoardGenerator.generate(d, seed: 77));
        final board = game.board;
        for (final ship in board.ship) {
          for (final n in board.neighbours[ship]) {
            expect(board.mines[n], isFalse);
            expect(game.revealed[n], isTrue);
          }
        }
      }
    });
  });

  group('MineGame: sweeping', () {
    test('a cell next to a mine opens alone and shows its number', () {
      final game = MineGame(ringBoard());
      final b = game.board;
      final move = game.reveal(cellAt(b, 2, 0));
      expect(move.opened, [cellAt(b, 2, 0)]);
      expect(move.exploded, isFalse);
      expect(move.origin, cellAt(b, 2, 0));
      expect(game.revealed[cellAt(b, 2, 0)], isTrue);
      expect(game.numberAt(cellAt(b, 2, 0)), 2);
      expect(hiddenSafeCells(game), hasLength(17));
    });

    test('open water floods: it spreads until it reaches numbers', () {
      final game = MineGame(wallBoard());
      final b = game.board;
      expect(hiddenSafeCells(game), hasLength(15));
      final move = game.reveal(cellAt(b, 3, 0));
      // All of column 0 (no mines near) and column 1 (the numbers along
      // the wall) open in one go.
      expect(move.opened.toSet(), {
        for (var r = 0; r < 7; r++) ...[cellAt(b, r, 0), cellAt(b, r, 1)],
      });
      expect(move.opened.first, cellAt(b, 3, 0), reason: 'spreads outwards');
      for (var r = 0; r < 7; r++) {
        expect(game.revealed[cellAt(b, r, 2)], isFalse, reason: 'the mines');
      }
      expect(game.numberAt(cellAt(b, 0, 1)), 2);
      expect(game.numberAt(cellAt(b, 3, 1)), 3);
      expect(game.isLost, isFalse);
      // The boxed-in corner is still closed, so the game goes on.
      expect(hiddenSafeCells(game), [cellAt(b, 0, 8)]);
      expect(game.isWon, isFalse);
    });

    test('a buoy stops the flood and is never swept away', () {
      final game = MineGame(wallBoard());
      final b = game.board;
      expect(game.toggleFlag(cellAt(b, 4, 0)), isTrue);
      final move = game.reveal(cellAt(b, 0, 0));
      expect(move.opened.toSet(), {
        for (var r = 0; r < 4; r++) ...[cellAt(b, r, 0), cellAt(b, r, 1)],
        cellAt(b, 4, 1),
      });
      expect(game.flagged[cellAt(b, 4, 0)], isTrue);
      expect(game.revealed[cellAt(b, 4, 0)], isFalse);
      expect(game.revealed[cellAt(b, 5, 0)], isFalse, reason: 'cut off');
    });

    test('sweeping a buoy, or clear water, does nothing', () {
      final game = MineGame(ringBoard());
      final b = game.board;
      final mine = cellAt(b, 1, 1);
      game.toggleFlag(mine);
      expect(game.reveal(mine).changed, isFalse, reason: 'buoys protect');
      expect(game.isLost, isFalse);
      expect(game.reveal(cellAt(b, 2, 2)).changed, isFalse);
      expect(game.reveal(b.ship.first).changed, isFalse);
    });

    test('sweeping a mine loses the game', () {
      final game = MineGame(ringBoard());
      final b = game.board;
      final mine = cellAt(b, 1, 1);
      final move = game.reveal(mine);
      expect(move.exploded, isTrue);
      expect(move.hitMines, [mine]);
      expect(move.opened, isEmpty);
      expect(game.isLost, isTrue);
      expect(game.isOver, isTrue);
      expect(game.isWon, isFalse);
      expect(game.exploded, [mine]);
      expect(game.revealed[mine], isFalse);

      // Nothing can be played until the extra life or a restart.
      final before = game.toJson().toString();
      expect(game.reveal(cellAt(b, 2, 0)).changed, isFalse);
      expect(game.toggleFlag(cellAt(b, 2, 0)), isFalse);
      expect(game.chord(cellAt(b, 2, 1)).changed, isFalse);
      expect(game.hintTarget(), isNull);
      expect(game.toJson().toString(), before);
    });
  });

  group('MineGame: buoys', () {
    test('drop and lift; only on closed water', () {
      final game = MineGame(ringBoard());
      final b = game.board;
      final cell = cellAt(b, 0, 0);
      expect(game.toggleFlag(cell), isTrue);
      expect(game.flagged[cell], isTrue);
      expect(game.isWrongFlag(cell), isTrue);
      expect(game.flagCount, 1);
      expect(game.toggleFlag(cell), isTrue);
      expect(game.flagged[cell], isFalse);
      expect(game.flagCount, 0);

      expect(game.toggleFlag(cellAt(b, 2, 2)), isFalse, reason: 'clear water');
      expect(game.toggleFlag(b.ship.first), isFalse, reason: 'the ship');
      expect(game.flagCount, 0);
    });

    test('there are exactly as many buoys as mines', () {
      final game = MineGame(ringBoard());
      final closed = [
        for (var i = 0; i < game.board.cells; i++)
          if (!game.revealed[i] && !game.board.mines[i]) i,
      ];
      for (final cell in closed.take(7)) {
        expect(game.toggleFlag(cell), isTrue);
      }
      expect(game.outOfBuoys, isTrue);
      expect(game.toggleFlag(closed[7]), isFalse, reason: 'none left');
      expect(game.flagCount, 7);
      // Lifting one frees it for somewhere else.
      expect(game.toggleFlag(closed[0]), isTrue);
      expect(game.toggleFlag(closed[7]), isTrue);
      expect(game.flagCount, 7);
    });
  });

  group('MineGame: chording', () {
    late MineGame game;
    late MineBoard b;
    late int number;

    setUp(() {
      game = MineGame(ringBoard());
      b = game.board;
      // This cleared cell shows 2: the mines at (1,1) and (3,0).
      number = cellAt(b, 2, 1);
      expect(game.revealed[number], isTrue);
      expect(game.numberAt(number), 2);
    });

    test('with the right buoys it sweeps the other neighbours', () {
      game.toggleFlag(cellAt(b, 1, 1));
      game.toggleFlag(cellAt(b, 3, 0));
      expect(game.flagsAround(number), 2);
      final move = game.chord(number);
      expect(move.opened.toSet(), {cellAt(b, 1, 0), cellAt(b, 2, 0)});
      expect(move.exploded, isFalse);
      expect(move.origin, number);
      expect(game.isLost, isFalse);
      // A second time there is nothing left to open.
      expect(game.chord(number).changed, isFalse);
    });

    test('with too few or too many buoys it does nothing', () {
      expect(game.chord(number).changed, isFalse);
      game.toggleFlag(cellAt(b, 1, 1));
      expect(game.chord(number).changed, isFalse, reason: '1 of 2');
      game.toggleFlag(cellAt(b, 3, 0));
      game.toggleFlag(cellAt(b, 1, 0));
      expect(game.flagsAround(number), 3);
      expect(game.chord(number).changed, isFalse, reason: '3 for a 2');
      expect(game.isLost, isFalse);
    });

    test('with a buoy in the wrong place it sets off the real mine', () {
      game.toggleFlag(cellAt(b, 1, 1));
      game.toggleFlag(cellAt(b, 2, 0)); // wrong: the mine is at (3,0)
      final move = game.chord(number);
      expect(move.exploded, isTrue);
      expect(move.hitMines, [cellAt(b, 3, 0)]);
      expect(move.opened, [cellAt(b, 1, 0)], reason: 'the safe one opens');
      expect(game.isLost, isTrue);
      expect(game.isWrongFlag(cellAt(b, 2, 0)), isTrue);
    });

    test('it does nothing on closed water, open water or the ship', () {
      expect(game.chord(cellAt(b, 0, 0)).changed, isFalse);
      expect(game.chord(cellAt(b, 3, 2)).changed, isFalse, reason: 'no number');
      expect(game.chord(b.ship[1]).changed, isFalse);
    });
  });

  group('MineGame: winning', () {
    test('by marking every mine: wrong buoys do not count', () {
      final game = MineGame(ringBoard());
      final mines = minesOf(game.board);
      for (final mine in mines.take(6)) {
        game.toggleFlag(mine);
        expect(game.isWon, isFalse);
      }
      // The seventh buoy goes on safe water.
      final wrong = hiddenSafeCells(game).first;
      game.toggleFlag(wrong);
      expect(game.flagCount, 7);
      expect(game.isWon, isFalse, reason: 'seven buoys, one of them wrong');
      // Moving it onto the last mine wins.
      game.toggleFlag(wrong);
      expect(game.isWon, isFalse);
      game.toggleFlag(mines.last);
      expect(game.isWon, isTrue);
      expect(game.isOver, isTrue);
      expect(game.isLost, isFalse);
      // The rest of the sea is cleared for the player.
      expect(hiddenSafeCells(game), isEmpty);
      expect(unmarkedMines(game), isEmpty);
      expect(game.flagCount, 7);
    });

    test('by clearing every safe cell: the mines get their buoys', () {
      final game = MineGame(ringBoard());
      final safe = hiddenSafeCells(game);
      for (final cell in safe.take(safe.length - 1)) {
        game.reveal(cell);
        expect(game.isWon, isFalse);
      }
      // One buoy was already out, correctly.
      game.toggleFlag(minesOf(game.board).first);
      expect(game.isWon, isFalse);
      game.reveal(safe.last);
      expect(game.isWon, isTrue);
      expect(unmarkedMines(game), isEmpty, reason: 'buoys placed for you');
      expect(game.flagCount, game.mineCount);
      for (final mine in minesOf(game.board)) {
        expect(game.revealed[mine], isFalse);
      }
    });

    test('a wrong buoy on the last safe cell keeps the game going', () {
      final game = MineGame(ringBoard());
      final safe = hiddenSafeCells(game);
      game.toggleFlag(safe.last);
      for (final cell in safe.take(safe.length - 1)) {
        game.reveal(cell);
      }
      expect(game.isWon, isFalse);
      game.toggleFlag(safe.last);
      game.reveal(safe.last);
      expect(game.isWon, isTrue);
    });

    test('a won game takes no more moves', () {
      final game = MineGame(ringBoard());
      for (final mine in minesOf(game.board)) {
        game.toggleFlag(mine);
      }
      expect(game.isWon, isTrue);
      final mine = minesOf(game.board).first;
      expect(game.toggleFlag(mine), isFalse);
      expect(game.reveal(mine).changed, isFalse);
      expect(game.isLost, isFalse);
      expect(game.useExtraLife(), isFalse);
    });
  });

  group('MineGame: the extra life', () {
    test('undoes the hit, marks the mine, once per board', () {
      final game = MineGame(ringBoard());
      final b = game.board;
      final first = cellAt(b, 1, 1);
      game.reveal(cellAt(b, 0, 0));
      game.elapsedSeconds = 30;
      game.reveal(first);
      expect(game.isLost, isTrue);
      expect(game.canUseExtraLife, isTrue);

      expect(game.useExtraLife(), isTrue);
      expect(game.isLost, isFalse);
      expect(game.exploded, isEmpty);
      expect(game.flagged[first], isTrue, reason: 'the mine gets a buoy');
      expect(game.revealed[first], isFalse);
      expect(game.extraLivesUsed, 1);
      expect(game.elapsedSeconds, 30, reason: 'the same game carries on');
      expect(game.revealed[cellAt(b, 0, 0)], isTrue);

      // Not while the game is going.
      expect(game.canUseExtraLife, isFalse);
      expect(game.useExtraLife(), isFalse);

      // A second mine ends it for good.
      game.reveal(cellAt(b, 3, 0));
      expect(game.isLost, isTrue);
      expect(game.canUseExtraLife, isFalse);
      expect(game.useExtraLife(), isFalse);
      expect(game.isLost, isTrue);
      expect(game.extraLivesUsed, MineGame.maxExtraLives);
    });

    test('marks every mine a chord set off', () {
      final game = MineGame(ringBoard());
      final b = game.board;
      game.toggleFlag(cellAt(b, 1, 0));
      game.toggleFlag(cellAt(b, 2, 0));
      final move = game.chord(cellAt(b, 2, 1));
      expect(move.hitMines.toSet(), {cellAt(b, 1, 1), cellAt(b, 3, 0)});
      expect(game.useExtraLife(), isTrue);
      expect(game.flagged[cellAt(b, 1, 1)], isTrue);
      expect(game.flagged[cellAt(b, 3, 0)], isTrue);
      expect(game.extraLivesUsed, 1);
    });

    test('wins the game if that mine was the last one unmarked', () {
      final game = MineGame(ringBoard());
      final mines = minesOf(game.board);
      for (final mine in mines.take(6)) {
        game.toggleFlag(mine);
      }
      game.reveal(mines.last);
      expect(game.isLost, isTrue);
      expect(game.useExtraLife(), isTrue);
      expect(game.isWon, isTrue);
    });

    test('does not win while a buoy is still in the wrong place', () {
      final game = MineGame(ringBoard());
      final mines = minesOf(game.board);
      for (final mine in mines.take(6)) {
        game.toggleFlag(mine);
      }
      final wrong = hiddenSafeCells(game).first;
      game.toggleFlag(wrong);
      // The seventh mine goes off; the extra life gives it a buoy. Now
      // every mine is marked, but there is an eighth, wrong buoy out.
      game.reveal(mines.last);
      expect(game.useExtraLife(), isTrue);
      expect(unmarkedMines(game), isEmpty);
      expect(game.flagCount, 8);
      expect(game.isWon, isFalse, reason: 'wrong buoys do not count');
      game.toggleFlag(wrong);
      expect(game.isWon, isTrue);
    });

    test('restarting the board is a fresh attempt', () {
      final game = MineGame(ringBoard());
      final b = game.board;
      game.reveal(cellAt(b, 0, 0));
      game.toggleFlag(cellAt(b, 6, 6));
      game.revealHint(game.hintTarget()!);
      game.elapsedSeconds = 99;
      game.reveal(cellAt(b, 1, 1));
      game.useExtraLife();
      game.reveal(cellAt(b, 3, 0));
      expect(game.isLost, isTrue);

      game.restart();
      expect(game.isLost, isFalse);
      expect(game.isWon, isFalse);
      expect(game.flagCount, 0);
      expect(game.elapsedSeconds, 0);
      expect(game.hintsUsed, 0);
      expect(game.extraLivesUsed, 0);
      expect(hiddenSafeCells(game), hasLength(18), reason: 'only the opening');
      game.reveal(cellAt(b, 1, 1));
      expect(game.canUseExtraLife, isTrue, reason: 'the life is back');
    });
  });

  group('MineGame: sonar scan (hint)', () {
    test('picks closed safe water next to clear water, near the ship', () {
      final game = MineGame(ringBoard());
      final target = game.hintTarget()!;
      expect(game.board.mines[target], isFalse);
      expect(game.revealed[target], isFalse);
      expect(
        game.board.neighbours[target].any((n) => game.revealed[n]),
        isTrue,
      );
      final move = game.revealHint(target);
      expect(move.opened, contains(target));
      expect(game.hintsUsed, 1);
      expect(game.isLost, isFalse);
    });

    test('never points at a mine, right to the last cell', () {
      final game = MineGame(ringBoard());
      var scans = 0;
      while (!game.isWon) {
        final target = game.hintTarget();
        expect(target, isNotNull);
        expect(game.board.mines[target!], isFalse);
        game.revealHint(target);
        scans++;
      }
      expect(scans, 18);
      expect(game.hintsUsed, 18);
      expect(game.hintTarget(), isNull);
    });

    test('lifts a wrong buoy if that is the only water left', () {
      final game = MineGame(ringBoard());
      final safe = hiddenSafeCells(game);
      for (final cell in safe.skip(1)) {
        game.reveal(cell);
      }
      game.toggleFlag(safe.first);
      expect(game.hintTarget(), safe.first);
      game.revealHint(safe.first);
      expect(game.isWon, isTrue);
    });

    test('refuses a mine', () {
      final game = MineGame(ringBoard());
      expect(game.revealHint(minesOf(game.board).first).changed, isFalse);
      expect(game.hintsUsed, 0);
      expect(game.isLost, isFalse);
    });
  });

  group('MineGame: saving', () {
    test('a game in progress comes back as it was', () {
      final game = MineGame(ringBoard(dailyKey: '2026-12-03'));
      final b = game.board;
      game.reveal(cellAt(b, 0, 0));
      game.toggleFlag(cellAt(b, 1, 1));
      game.toggleFlag(cellAt(b, 6, 6));
      game.revealHint(game.hintTarget()!);
      game.elapsedSeconds = 75;

      final loaded = MineGame.fromJson(game.toJson())!;
      expect(loaded.revealed, game.revealed);
      expect(loaded.flagged, game.flagged);
      expect(loaded.elapsedSeconds, 75);
      expect(loaded.hintsUsed, 1);
      expect(loaded.extraLivesUsed, 0);
      expect(loaded.board.mines, b.mines);
      expect(loaded.board.dailyKey, '2026-12-03');
      expect(loaded.isLost, isFalse);
      expect(loaded.isWon, isFalse);
    });

    test('a lost game is still lost, and its extra life still counts', () {
      final game = MineGame(ringBoard());
      final b = game.board;
      game.reveal(cellAt(b, 1, 1));
      var loaded = MineGame.fromJson(game.toJson())!;
      expect(loaded.isLost, isTrue);
      expect(loaded.exploded, [cellAt(b, 1, 1)]);
      expect(loaded.canUseExtraLife, isTrue);

      loaded.useExtraLife();
      loaded.reveal(cellAt(b, 3, 0));
      loaded = MineGame.fromJson(loaded.toJson())!;
      expect(loaded.isLost, isTrue);
      expect(loaded.extraLivesUsed, 1);
      expect(loaded.canUseExtraLife, isFalse, reason: 'also after a reload');
    });

    test('missing or damaged saves are ignored', () {
      final json = MineGame(ringBoard()).toJson();
      expect(MineGame.fromJson(null), isNull);
      expect(MineGame.fromJson({}), isNull);
      expect(MineGame.fromJson({...json, 'version': 2}), isNull);
      expect(MineGame.fromJson({...json, 'revealed': '101'}), isNull);
      expect(MineGame.fromJson({...json, 'board': 'nope'}), isNull);
      expect(
        MineGame.fromJson({
          ...json,
          'exploded': [3],
        }),
        isNull,
      );
      // A mine marked as clear water can not be right.
      final revealed = (json['revealed'] as String).split('');
      revealed[minesOf(ringBoard()).first] = '1';
      expect(MineGame.fromJson({...json, 'revealed': revealed.join()}), isNull);
    });
  });

  // ---- The controller -------------------------------------------------------

  /// Opens [game] through the controller, as "Continue" would.
  Future<GameController> open(GameServices services, MineGame game) async {
    await services.saveSlot('current').save(game.toJson());
    return GameController.resume(services)!..resumeTimer();
  }

  GameServices newServices() =>
      GameServices.inMemory(gameId: 'minesweeper', ownSettings: true);
  RecordingHaptics hapticsOf(GameServices s) =>
      s.feedback.haptics as RecordingHaptics;
  RecordingSoundPlayer soundsOf(GameServices s) =>
      s.feedback.sounds as RecordingSoundPlayer;

  group('GameController', () {
    test(
      'Expert and Admiral each keep their own stats and best time',
      () async {
        final services = newServices();
        for (final (d, seconds) in [
          (Difficulty.expert, 301),
          (Difficulty.admiral, 902),
        ]) {
          final c = await GameController.newGame(services, d, seed: 11);
          expect(c.statsMode, d.name);
          expect(c.game.board.difficulty, d);
          expect(c.game.board.noGuess, isTrue);
          c.resumeTimer();
          c.game.elapsedSeconds = seconds;
          for (final mine in minesOf(c.game.board)) {
            c.longPress(mine);
          }
          expect(c.isWon, isTrue);
          await Future<void>.delayed(Duration.zero);
          expect(c.outcome!.difficulty, d);
          expect(c.outcome!.mines, d.mines);
          expect(c.outcome!.isNewBest, isTrue);
          c.dispose();
        }
        final expert = services.stats.statsFor('expert');
        final admiral = services.stats.statsFor('admiral');
        expect((expert.played, expert.won, expert.bestSeconds), (1, 1, 301));
        expect((admiral.played, admiral.won, admiral.bestSeconds), (1, 1, 902));
        for (final other in ['easy', 'medium', 'hard', 'daily']) {
          expect(services.stats.statsFor(other).played, 0, reason: other);
        }

        // A slower Expert win does not touch the best time, and never
        // Admiral's.
        final c = await GameController.newGame(
          services,
          Difficulty.expert,
          seed: 12,
        );
        c.resumeTimer();
        c.game.elapsedSeconds = 400;
        for (final mine in minesOf(c.game.board)) {
          c.longPress(mine);
        }
        await Future<void>.delayed(Duration.zero);
        expect(c.outcome!.isNewBest, isFalse);
        expect(c.outcome!.previousBestSeconds, 301);
        expect(services.stats.statsFor('expert').bestSeconds, 301);
        expect(services.stats.statsFor('admiral').bestSeconds, 902);
        c.dispose();
      },
    );

    test('a big game is saved and continued like any other', () async {
      final services = newServices();
      final c = await GameController.newGame(
        services,
        Difficulty.admiral,
        seed: 5,
      );
      final safe = hiddenSafeCells(c.game).first;
      final mine = minesOf(c.game.board).first;
      c.resumeTimer();
      c.tap(safe);
      c.longPress(mine);
      c.dispose();
      await Future<void>.delayed(Duration.zero);

      final again = GameController.resume(services)!;
      expect(again.game.board.difficulty, Difficulty.admiral);
      expect(again.game.board.mines, c.game.board.mines);
      expect(again.game.board.cells, 975);
      expect(again.game.revealed[safe], isTrue);
      expect(again.game.flagged[mine], isTrue);
      expect(again.game.flagCount, 1);
      again.dispose();
    });

    test('a new game is saved, counted and ready to continue', () async {
      final services = newServices();
      expect(GameController.resume(services), isNull);
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 7,
      );
      expect(c.game.board.difficulty, Difficulty.easy);
      expect(c.statsMode, 'easy');
      expect(c.isDaily, isFalse);
      expect(services.stats.statsFor('easy').played, 1);
      expect(GameController.peekSavedGame(services), isNotNull);
      c.dispose();

      final again = GameController.resume(services)!;
      expect(again.game.board.mines, c.game.board.mines);
      again.dispose();
    });

    test('the clock runs, pauses and saves', () async {
      final services = newServices();
      final c = await open(services, MineGame(ringBoard()));
      expect(c.isPaused, isFalse);
      for (var k = 0; k < 7; k++) {
        c.tickForTesting();
      }
      expect(c.game.elapsedSeconds, 7);
      expect(GameController.peekSavedGame(services)!.elapsedSeconds, 5);
      c.pauseTimer();
      expect(c.isPaused, isTrue);
      expect(GameController.peekSavedGame(services)!.elapsedSeconds, 7);

      // Nothing can be played while paused.
      final b = c.game.board;
      c.tap(cellAt(b, 0, 0));
      c.longPress(cellAt(b, 0, 0));
      expect(c.game.revealed[cellAt(b, 0, 0)], isFalse);
      expect(c.game.flagCount, 0);
      c.dispose();
    });

    test('a tap sweeps; in buoy mode it drops and lifts buoys', () async {
      final services = newServices();
      final c = await open(services, MineGame(ringBoard()));
      final b = c.game.board;

      c.tap(cellAt(b, 0, 0));
      expect(c.game.revealed[cellAt(b, 0, 0)], isTrue);
      expect(c.lastEvent!.kind, BoardEventKind.opened);
      expect(c.lastEvent!.origin, cellAt(b, 0, 0));
      expect(c.lastEvent!.cells, [cellAt(b, 0, 0)]);
      expect(hapticsOf(services).played.last, FeedbackEvent.place);

      expect(c.flagMode, isFalse);
      c.setFlagMode(true);
      expect(c.flagMode, isTrue);
      final mine = cellAt(b, 1, 1);
      c.tap(mine);
      expect(c.game.flagged[mine], isTrue, reason: 'a buoy, not a blast');
      expect(c.isLost, isFalse);
      expect(hapticsOf(services).played.last, FeedbackEvent.select);
      c.tap(mine);
      expect(c.game.flagged[mine], isFalse);

      // Back in sweep mode a buoy protects its cell from a slip.
      c.tap(mine);
      c.setFlagMode(false);
      c.tap(mine);
      expect(c.isLost, isFalse);
      expect(c.game.flagged[mine], isTrue);
      c.dispose();
    });

    test('a long press drops a buoy in either mode', () async {
      final services = newServices();
      final c = await open(services, MineGame(ringBoard()));
      final b = c.game.board;
      c.longPress(cellAt(b, 1, 1));
      expect(c.game.flagged[cellAt(b, 1, 1)], isTrue);
      c.setFlagMode(true);
      c.longPress(cellAt(b, 3, 0));
      expect(c.game.flagged[cellAt(b, 3, 0)], isTrue);
      c.longPress(cellAt(b, 3, 0));
      expect(c.game.flagged[cellAt(b, 3, 0)], isFalse);
      // On clear water it does nothing.
      c.longPress(cellAt(b, 2, 2));
      expect(c.game.flagCount, 1);
      c.dispose();
    });

    test('tapping a number with its buoys in place sweeps around it, in '
        'either mode', () async {
      for (final flagMode in [false, true]) {
        final services = newServices();
        final c = await open(services, MineGame(ringBoard()));
        final b = c.game.board;
        c.longPress(cellAt(b, 1, 1));
        c.longPress(cellAt(b, 3, 0));
        c.setFlagMode(flagMode);
        c.tap(cellAt(b, 2, 1));
        expect(c.game.revealed[cellAt(b, 1, 0)], isTrue);
        expect(c.game.revealed[cellAt(b, 2, 0)], isTrue);
        expect(c.lastEvent!.cells.toSet(), {cellAt(b, 1, 0), cellAt(b, 2, 0)});
        c.dispose();
      }
    });

    test('one buoy too many is refused with a nudge', () async {
      final services = newServices();
      final c = await open(services, MineGame(ringBoard()));
      final closed = hiddenSafeCells(c.game);
      for (final cell in closed.take(7)) {
        c.longPress(cell);
      }
      expect(c.outOfBuoysNudge, isFalse);
      c.longPress(closed[7]);
      expect(c.game.flagCount, 7);
      expect(c.outOfBuoysNudge, isTrue);
      expect(hapticsOf(services).played.last, FeedbackEvent.error);
      // Lifting one clears the nudge.
      c.longPress(closed[0]);
      expect(c.outOfBuoysNudge, isFalse);
      c.dispose();
    });

    test(
      'hitting a mine: boom, the clock stops and the loss is saved',
      () async {
        final services = newServices();
        await services.settings.setSoundEnabled(true);
        final c = await open(services, MineGame(ringBoard()));
        final b = c.game.board;
        c.tap(cellAt(b, 1, 1));
        expect(c.isLost, isTrue);
        expect(c.isPaused, isTrue);
        expect(c.lastEvent!.kind, BoardEventKind.exploded);
        expect(c.lastEvent!.origin, cellAt(b, 1, 1));
        expect(hapticsOf(services).played.last, FeedbackEvent.explode);
        expect(soundsOf(services).played.last, GameSounds.boom);

        // Nothing more can be played, and the clock can not be restarted.
        c.tap(cellAt(b, 0, 0));
        c.longPress(cellAt(b, 0, 0));
        c.resumeTimer();
        expect(c.game.revealed[cellAt(b, 0, 0)], isFalse);
        expect(c.game.flagCount, 0);
        expect(c.isPaused, isTrue);
        expect(c.hintTarget, isNull);

        // The lost game survives leaving and coming back.
        await Future<void>.delayed(Duration.zero);
        final reopened = GameController.resume(services)!;
        expect(reopened.isLost, isTrue);
        expect(reopened.canUseExtraLife, isTrue);
        reopened.dispose();
        c.dispose();
      },
    );

    test('the extra life repairs the ship once; then try again', () async {
      final services = newServices();
      final c = await open(services, MineGame(ringBoard()));
      final b = c.game.board;
      c.tap(cellAt(b, 0, 0));
      c.tap(cellAt(b, 1, 1));
      expect(c.canUseExtraLife, isTrue);

      expect(c.useExtraLife(), isTrue);
      expect(c.isLost, isFalse);
      expect(c.isPaused, isFalse, reason: 'the clock runs again');
      expect(c.lastEvent!.kind, BoardEventKind.repaired);
      expect(c.game.flagged[cellAt(b, 1, 1)], isTrue);
      expect(c.game.revealed[cellAt(b, 0, 0)], isTrue, reason: 'same board');
      await Future<void>.delayed(Duration.zero);
      expect(GameController.peekSavedGame(services)!.extraLivesUsed, 1);

      c.tap(cellAt(b, 3, 0));
      expect(c.isLost, isTrue);
      expect(c.canUseExtraLife, isFalse);
      expect(c.useExtraLife(), isFalse);

      final played = services.stats.statsFor('easy').played;
      await c.restart();
      expect(c.isLost, isFalse);
      expect(c.isPaused, isFalse);
      expect(c.flagMode, isFalse);
      expect(c.lastEvent!.kind, BoardEventKind.restarted);
      expect(c.game.flagCount, 0);
      expect(c.game.extraLivesUsed, 0);
      expect(hiddenSafeCells(c.game), hasLength(18));
      expect(
        services.stats.statsFor('easy').played,
        played + 1,
        reason: 'a new attempt',
      );
      c.dispose();
    });

    test('winning records the result and clears the save', () async {
      final services = newServices();
      await services.settings.setSoundEnabled(true);
      final c = await open(services, MineGame(ringBoard()));
      await services.stats.recordStart('easy');
      c.game.elapsedSeconds = 48;
      for (final mine in minesOf(c.game.board)) {
        c.longPress(mine);
      }
      expect(c.isWon, isTrue);
      expect(c.isPaused, isTrue);
      expect(c.lastEvent!.kind, BoardEventKind.won);
      expect(soundsOf(services).played.last, GameSounds.complete);
      await Future<void>.delayed(Duration.zero);

      final outcome = c.outcome!;
      expect(outcome.seconds, 48);
      expect(outcome.mines, 7);
      expect(outcome.hintsUsed, 0);
      expect(outcome.isNewBest, isTrue);
      expect(outcome.dailyStreak, isNull);
      expect(services.stats.statsFor('easy').won, 1);
      expect(services.stats.statsFor('easy').bestSeconds, 48);
      expect(GameController.peekSavedGame(services), isNull);
      expect(GameController.resume(services), isNull);
      c.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(GameController.peekSavedGame(services), isNull);
    });

    test('with this game\'s sounds, a win is the ship\'s horn', () async {
      final services = GameServices.inMemory(
        gameId: 'minesweeper',
        ownSettings: true,
        feedbackSounds: minefieldSounds,
      );
      await services.settings.setSoundEnabled(true);
      final c = await open(services, MineGame(ringBoard()));
      final b = c.game.board;
      c.tap(cellAt(b, 0, 0));
      expect(soundsOf(services).played.last, GameSounds.place);
      for (final mine in minesOf(b)) {
        c.longPress(mine);
      }
      expect(c.isWon, isTrue);
      expect(soundsOf(services).played.last, GameSounds.horn);
      expect(soundsOf(services).played, isNot(contains(GameSounds.complete)));
      await Future<void>.delayed(Duration.zero);
      c.dispose();

      // A mine still booms.
      final lost = await open(services, MineGame(ringBoard()));
      lost.tap(cellAt(b, 1, 1));
      expect(soundsOf(services).played.last, GameSounds.boom);
      lost.dispose();
    });

    test('a sonar scan clears one safe cell and is counted', () async {
      final services = newServices();
      final c = await open(services, MineGame(ringBoard()));
      final target = c.hintTarget!;
      c.applyHint(target);
      expect(c.game.revealed[target], isTrue);
      expect(c.game.hintsUsed, 1);
      expect(c.lastEvent!.kind, BoardEventKind.opened);
      c.dispose();
    });

    test(
      'an abandoned game never saves over the one that replaced it',
      () async {
        final services = newServices();
        final lost = await open(services, MineGame(ringBoard()));
        lost.tap(cellAt(lost.game.board, 1, 1));
        lost.abandon();
        final fresh = await GameController.newGame(
          services,
          Difficulty.easy,
          seed: 3,
        );
        lost.dispose();
        await Future<void>.delayed(Duration.zero);
        final saved = GameController.peekSavedGame(services)!;
        expect(saved.isLost, isFalse);
        expect(saved.board.mines, fresh.game.board.mines);
        fresh.dispose();
      },
    );
  });

  group('GameController: the daily board', () {
    final today = DateTime(2026, 12, 3, 10);

    test('is the same board all day and keeps its progress', () async {
      final services = newServices();
      final c = await GameController.daily(services, today);
      c.resumeTimer();
      expect(c.isDaily, isTrue);
      expect(c.statsMode, 'daily');
      expect(c.game.board.mines, MineBoardGenerator.daily(today).mines);
      expect(services.stats.statsFor('daily').played, 1);
      final cell = hiddenSafeCells(c.game).first;
      c.tap(cell);
      c.dispose();
      await Future<void>.delayed(Duration.zero);

      expect(GameController.peekDailyGame(services, today), isNotNull);
      final later = await GameController.daily(
        services,
        DateTime(2026, 12, 3, 22),
      );
      expect(later.game.revealed[cell], isTrue);
      expect(services.stats.statsFor('daily').played, 1, reason: 'resumed');
      later.dispose();

      // The next day brings a new board; yesterday's is not offered.
      final tomorrow = DateTime(2026, 12, 4, 9);
      expect(GameController.peekDailyGame(services, tomorrow), isNull);
      final next = await GameController.daily(services, tomorrow);
      expect(next.game.board.dailyKey, '2026-12-04');
      expect(next.game.board.mines, isNot(c.game.board.mines));
      next.dispose();
    });

    test('does not touch the ordinary saved game', () async {
      final services = newServices();
      final normal = await GameController.newGame(
        services,
        Difficulty.hard,
        seed: 5,
      );
      normal.dispose();
      final daily = await GameController.daily(services, today);
      daily.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(
        GameController.peekSavedGame(services)!.board.difficulty,
        Difficulty.hard,
      );
      expect(
        GameController.peekDailyGame(services, today)!.board.isDaily,
        isTrue,
      );
    });

    test('winning it counts towards the shared daily streak', () async {
      final services = newServices();
      final c = await GameController.daily(services, today);
      c.resumeTimer();
      for (final mine in minesOf(c.game.board)) {
        c.longPress(mine);
      }
      expect(c.isWon, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(c.outcome!.dailyStreak, 1);
      expect(services.streak.isCompleted(today), isTrue);
      expect(services.streak.currentStreak(today), 1);
      expect(services.stats.statsFor('daily').won, 1);
      expect(GameController.peekDailyGame(services, today), isNull);
      c.dispose();
    });

    test('a three-day streak earns the shared reward', () async {
      final services = newServices();
      GameOutcome? last;
      for (var day = 1; day <= 3; day++) {
        final date = DateTime(2026, 12, day, 10);
        final c = await GameController.daily(services, date);
        c.resumeTimer();
        for (final mine in minesOf(c.game.board)) {
          c.longPress(mine);
        }
        await Future<void>.delayed(Duration.zero);
        last = c.outcome;
        c.dispose();
      }
      expect(last!.dailyStreak, 3);
      expect(last.rewards, isNotEmpty, reason: 'the day-3 milestone');
      expect(services.rewards.hints, greaterThan(0), reason: 'free scans');
    });
  });
}
