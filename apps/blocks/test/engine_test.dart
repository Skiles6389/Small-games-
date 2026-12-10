import 'package:blocks/engine/board.dart';
import 'package:blocks/engine/piece.dart';
import 'package:blocks/engine/scoring.dart';
import 'package:blocks/game/block_game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

BlockPiece piece(String id) => PieceCatalog.byId[id]!;

void main() {
  group('placement', () {
    test('a single block fits on an empty board', () {
      final board = BlockBoard();
      expect(board.canPlace(piece('o1'), 0, 0), isTrue);
      expect(board.canPlaceAnywhere(piece('o1')), isTrue);
    });

    test('a piece cannot overlap a filled cell', () {
      final board = BlockBoard();
      board.place(piece('o1'), 0, 0, comboBefore: 0);
      expect(board.canPlace(piece('o1'), 0, 0), isFalse);
      expect(board.canPlace(piece('h2'), 0, 0), isFalse);
      expect(board.canPlace(piece('h2'), 0, 1), isTrue);
    });

    test('a piece cannot hang off the edge', () {
      final board = BlockBoard();
      expect(board.canPlace(piece('h5'), 0, 4), isFalse);
      expect(board.canPlace(piece('h5'), 0, 3), isTrue);
      expect(board.canPlace(piece('v5'), 4, 0), isFalse);
      expect(board.canPlace(piece('v5'), 3, 0), isTrue);
    });

    test('place writes the piece color onto the board', () {
      final board = BlockBoard();
      final p = piece('sq2');
      final result = board.place(p, 2, 3, comboBefore: 0)!;
      expect(result.filled, hasLength(4));
      expect(board.at(2, 3), p.colorIndex);
      expect(board.at(3, 4), p.colorIndex);
      expect(board.at(0, 0), BlockBoard.empty);
    });
  });

  group('line clearing', () {
    test('a full row clears', () {
      final board = BlockBoard();
      for (var c = 0; c < 7; c++) {
        board.cells[board.index(0, c)] = 1;
      }
      final result = board.place(piece('o1'), 0, 7, comboBefore: 0)!;
      expect(result.clearedRows, [0]);
      expect(result.clearedCols, isEmpty);
      expect(result.linesCleared, 1);
      for (var c = 0; c < 8; c++) {
        expect(board.at(0, c), BlockBoard.empty);
      }
    });

    test('a full column clears', () {
      final board = BlockBoard();
      for (var r = 0; r < 7; r++) {
        board.cells[board.index(r, 3)] = 2;
      }
      final result = board.place(piece('o1'), 7, 3, comboBefore: 0)!;
      expect(result.clearedCols, [3]);
      expect(result.clearedRows, isEmpty);
      for (var r = 0; r < 8; r++) {
        expect(board.at(r, 3), BlockBoard.empty);
      }
    });

    test('rows and columns clear at the same time', () {
      final board = BlockBoard();
      for (var c = 0; c < 7; c++) {
        board.cells[board.index(7, c)] = 3;
      }
      for (var r = 0; r < 7; r++) {
        board.cells[board.index(r, 7)] = 3;
      }
      final result = board.place(piece('o1'), 7, 7, comboBefore: 0)!;
      expect(result.clearedRows, [7]);
      expect(result.clearedCols, [7]);
      expect(result.linesCleared, 2);
      expect(board.at(7, 7), BlockBoard.empty);
      expect(board.at(7, 0), BlockBoard.empty);
      expect(board.at(0, 7), BlockBoard.empty);
    });
  });

  group('scoring', () {
    test('placing without a clear scores one point per cell', () {
      expect(scoreFor(cellsPlaced: 4, linesCleared: 0, comboBefore: 0), 4);
    });

    test('one line clear pays a 10-point bonus', () {
      expect(scoreFor(cellsPlaced: 1, linesCleared: 1, comboBefore: 0), 11);
    });

    test('multi-line clears use a triangular bonus', () {
      expect(scoreFor(cellsPlaced: 1, linesCleared: 2, comboBefore: 0), 31);
      expect(scoreFor(cellsPlaced: 1, linesCleared: 3, comboBefore: 0), 61);
    });

    test('combo multiplies the clear bonus', () {
      expect(scoreFor(cellsPlaced: 1, linesCleared: 1, comboBefore: 2), 31);
    });

    test('the game bumps combo after a clear and resets otherwise', () {
      final game = BlockGame(seed: 1, random: SeededRandom(1));
      game.tray[0] = piece('o1');
      game.tray[1] = piece('o1');
      game.tray[2] = piece('o1');
      for (var c = 0; c < 7; c++) {
        game.board.cells[game.board.index(0, c)] = 1;
      }
      final cleared = game.placePiece(0, 0, 7)!;
      expect(cleared.linesCleared, 1);
      expect(game.combo, 1);
      expect(game.score, greaterThan(1));

      final quiet = game.placePiece(1, 3, 3)!;
      expect(quiet.linesCleared, 0);
      expect(game.combo, 0);
    });
  });

  group('game over', () {
    test('game over when no remaining tray piece fits', () {
      final game = BlockGame(
        board: BlockBoard(cells: List<int>.filled(64, 1)),
        tray: [piece('o1'), null, null],
        random: SeededRandom(1),
      );
      expect(game.board.canPlaceAnywhere(piece('o1')), isFalse);
      expect(game.isGameOver, isTrue);
    });

    test('a new game deals three pieces and is playable', () {
      final game = BlockGame(seed: 42, random: SeededRandom(42));
      expect(game.trayRemaining, 3);
      expect(game.isGameOver, isFalse);
    });

    test('not game over when at least one piece still fits', () {
      final board = BlockBoard();
      for (var i = 1; i < 64; i++) {
        board.cells[i] = 1;
      }
      final game = BlockGame(
        board: board,
        tray: [piece('o1'), piece('sq2'), piece('h5')],
        random: SeededRandom(1),
      );
      expect(game.board.canPlaceAnywhere(piece('o1')), isTrue);
      expect(game.isGameOver, isFalse);
    });

    test('continue clears cells and spends the one continue', () {
      final game = BlockGame(
        board: BlockBoard(cells: List<int>.filled(64, 1)),
        tray: [piece('sq3'), piece('h5'), piece('v5')],
        random: SeededRandom(99),
      );
      expect(game.isGameOver, isTrue);
      expect(game.useContinue(), isTrue);
      expect(game.continuesUsed, 1);
      expect(game.canContinue, isFalse);
      expect(game.board.filledCount, lessThan(64));
      expect(game.useContinue(), isFalse);
    });
  });

  group('catalog', () {
    test('includes the shapes the brief asked for', () {
      final ids = PieceCatalog.all.map((p) => p.id).toSet();
      expect(ids, containsAll(['o1', 'h2', 'h5', 'v2', 'v5', 'sq2', 'sq3']));
      expect(ids.where((id) => id.startsWith('l')), isNotEmpty);
      expect(ids.where((id) => id.startsWith('j')), isNotEmpty);
      expect(ids.where((id) => id.startsWith('t')), isNotEmpty);
      expect(ids.where((id) => id.startsWith('s')), isNotEmpty);
      expect(ids.where((id) => id.startsWith('z')), isNotEmpty);
    });
  });

  group('persistence', () {
    test('round-trips a mid-game board', () {
      final game = BlockGame(seed: 7, random: SeededRandom(7));
      game.tray[0] = piece('h3');
      game.placePiece(0, 0, 0);
      final json = game.toJson();
      final restored = BlockGame.fromJson(json)!;
      expect(restored.score, game.score);
      expect(restored.board.toList(), game.board.toList());
      expect(restored.tray[0]?.id, game.tray[0]?.id);
    });
  });
}
