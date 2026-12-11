import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:merge2048/engine/board_size.dart';
import 'package:merge2048/engine/direction.dart';
import 'package:merge2048/engine/merge_engine.dart';
import 'package:merge2048/engine/tile.dart';
import 'package:merge2048/game/merge_game.dart';

void main() {
  test('new game starts with two tiles', () {
    final game = MergeGame.newGame(seed: 1);
    expect(game.tiles, hasLength(2));
    expect(game.score, 0);
    expect(game.size, BoardSize.classic);
  });

  test('merging two 2s makes a 4 and scores 4', () {
    final engine = MergeEngine(
      size: BoardSize.classic,
      tiles: [
        Tile(id: 1, value: 2, row: 0, col: 0),
        Tile(id: 2, value: 2, row: 0, col: 1),
      ],
      nextId: 3,
      random: math.Random(7),
    );
    final result = engine.move(Direction.left);
    expect(result.moved, isTrue);
    expect(result.scoreGained, 4);
    expect(engine.score, 4);
    expect(engine.tiles.where((t) => t.value == 4), hasLength(1));
    expect(engine.tiles, hasLength(2)); // merge product + spawn
  });

  test('a blocked swipe does nothing', () {
    final engine = MergeEngine(
      size: BoardSize.classic,
      tiles: [
        Tile(id: 1, value: 2, row: 0, col: 0),
        Tile(id: 2, value: 4, row: 0, col: 1),
      ],
      nextId: 3,
      random: math.Random(7),
    );
    final result = engine.move(Direction.left);
    expect(result.moved, isFalse);
    expect(engine.score, 0);
    expect(engine.tiles, hasLength(2));
  });

  test('reaching 2048 sets won', () {
    final engine = MergeEngine(
      size: BoardSize.classic,
      tiles: [
        Tile(id: 1, value: 1024, row: 0, col: 0),
        Tile(id: 2, value: 1024, row: 0, col: 1),
      ],
      nextId: 3,
      random: math.Random(7),
    );
    final result = engine.move(Direction.left);
    expect(result.reached2048, isTrue);
    expect(engine.won, isTrue);
    expect(engine.showWinPrompt, isTrue);
    engine.keepGoing = true;
    expect(engine.showWinPrompt, isFalse);
  });

  test('game over when full with no merges', () {
    final tiles = <Tile>[];
    var id = 1;
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        tiles.add(
          Tile(id: id++, value: (r + c).isEven ? 2 : 4, row: r, col: c),
        );
      }
    }
    final engine = MergeEngine(
      size: BoardSize.classic,
      tiles: tiles,
      nextId: id,
    );
    expect(engine.isGameOver, isTrue);
  });

  test('undo restores the previous board and spends the free undo', () {
    final game = MergeGame(
      engine: MergeEngine(
        size: BoardSize.classic,
        tiles: [
          Tile(id: 1, value: 2, row: 0, col: 0),
          Tile(id: 2, value: 2, row: 0, col: 1),
        ],
        nextId: 3,
        freeUndosLeft: 1,
        random: math.Random(7),
      ),
    );
    expect(game.swipe(Direction.left), isNotNull);
    expect(game.canUndoFree, isTrue);
    expect(game.undo(spendFree: true), isTrue);
    expect(game.freeUndosLeft, 0);
    expect(game.tiles, hasLength(2));
    expect(game.score, 0);
    expect(game.canUndoFree, isFalse);
  });

  test('json round-trip keeps the board', () {
    final game = MergeGame.newGame(seed: 42);
    game.swipe(Direction.right);
    final restored = MergeGame.fromJson(game.toJson());
    expect(restored, isNotNull);
    expect(restored!.score, game.score);
    expect(restored.tiles.length, game.tiles.length);
    expect(restored.size, BoardSize.classic);
  });

  test('5×5 board has twenty-five cells', () {
    final game = MergeGame.newGame(size: BoardSize.large, seed: 3);
    expect(game.size.side, 5);
    expect(game.engine.cellCount, 25);
    expect(game.tiles, hasLength(2));
  });
}
