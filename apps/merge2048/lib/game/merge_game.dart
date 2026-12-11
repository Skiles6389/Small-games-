import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import '../engine/board_size.dart';
import '../engine/direction.dart';
import '../engine/merge_engine.dart';
import '../engine/tile.dart';

/// Rules and state for one Gem Merge run. Plain Dart for easy testing.
class MergeGame {
  MergeGame({
    required this.engine,
    this.seed,
    this.dailyKey,
  });

  static const gameId = 'merge2048';
  static const winTile = 2048;

  final MergeEngine engine;
  final int? seed;
  final String? dailyKey;

  /// Last successful move, for undo. Cleared after undo.
  MergeSnapshot? undoSnapshot;

  BoardSize get size => engine.size;
  int get score => engine.score;
  int get bestTile => engine.bestTile;
  bool get won => engine.won;
  bool get keepGoing => engine.keepGoing;
  bool get isGameOver => engine.isGameOver;
  bool get showWinPrompt => engine.showWinPrompt;
  int get freeUndosLeft => engine.freeUndosLeft;
  List<Tile> get tiles => engine.tiles;
  bool get isDaily => dailyKey != null;

  bool get canUndoFree => undoSnapshot != null && engine.freeUndosLeft > 0;
  bool get canUndoWithReward => undoSnapshot != null;

  factory MergeGame.newGame({
    BoardSize size = BoardSize.classic,
    int? seed,
  }) {
    final s = seed ?? _randomSeed();
    return MergeGame(
      engine: MergeEngine.newGame(size: size, seed: s),
      seed: s,
    );
  }

  factory MergeGame.daily(DateTime today) {
    final key = DailyPuzzle.dateKey(today);
    final seed = DailyPuzzle.seedFor(gameId, today);
    return MergeGame(
      engine: MergeEngine.newGame(size: BoardSize.classic, seed: seed),
      seed: seed,
      dailyKey: key,
    );
  }

  static int _randomSeed() =>
      math.Random().nextInt(0x7FFFFFFF) ^ DateTime.now().microsecondsSinceEpoch;

  MoveResult? swipe(Direction direction) {
    if (isGameOver) return null;
    if (showWinPrompt) return null;
    final before = engine.snapshot();
    final result = engine.move(direction);
    if (!result.moved) return null;
    undoSnapshot = before;
    return result;
  }

  void acceptWin() {
    engine.keepGoing = true;
  }

  /// Restores the previous board. Spends the free undo when [spendFree] is true.
  bool undo({required bool spendFree}) {
    final snap = undoSnapshot;
    if (snap == null) return false;
    if (spendFree) {
      if (engine.freeUndosLeft <= 0) return false;
      engine.freeUndosLeft -= 1;
    }
    engine.restore(snap);
    // After undo, free-undo count from the snapshot would restore the spent
    // credit — keep the spent value.
    if (spendFree) {
      engine.freeUndosLeft = snap.freeUndosLeft - 1;
    }
    undoSnapshot = null;
    return true;
  }

  Map<String, dynamic> toJson() => {
        ...engine.toJson(),
        'seed': seed,
        'dailyKey': dailyKey,
        'undo': undoSnapshot == null
            ? null
            : {
                'size': undoSnapshot!.size.id,
                'tiles': [for (final t in undoSnapshot!.tiles) t.toJson()],
                'score': undoSnapshot!.score,
                'bestTile': undoSnapshot!.bestTile,
                'won': undoSnapshot!.won,
                'keepGoing': undoSnapshot!.keepGoing,
                'freeUndosLeft': undoSnapshot!.freeUndosLeft,
                'nextId': undoSnapshot!.nextId,
              },
      };

  static MergeGame? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final engine = MergeEngine.fromJson(json);
    if (engine == null) return null;
    final game = MergeGame(
      engine: engine,
      seed: json['seed'] as int?,
      dailyKey: json['dailyKey'] as String?,
    );
    final undo = json['undo'];
    if (undo is Map<String, dynamic>) {
      final snapEngine = MergeEngine.fromJson(undo);
      if (snapEngine != null) {
        game.undoSnapshot = snapEngine.snapshot();
      }
    }
    return game;
  }
}
