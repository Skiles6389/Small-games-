import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import '../engine/board.dart';
import '../engine/piece.dart';

/// The rules and state of a Block Drop game. Plain Dart (no Flutter), so it
/// is easy to unit test.
class BlockGame {
  BlockGame({
    BlockBoard? board,
    List<BlockPiece?>? tray,
    this.score = 0,
    this.combo = 0,
    this.continuesUsed = 0,
    this.seed,
    this.dailyKey,
    math.Random? random,
  }) : board = board ?? BlockBoard(),
       tray = tray ?? List<BlockPiece?>.filled(traySize, null),
       _random = random ?? math.Random() {
    if (this.tray.every((p) => p == null)) {
      dealTray();
    }
  }

  static const traySize = 3;
  static const maxContinues = 1;
  static const gameId = 'blocks';

  final BlockBoard board;
  final List<BlockPiece?> tray;
  final math.Random _random;

  int score;
  int combo;

  /// Continues used this run (at most [maxContinues]).
  int continuesUsed;

  /// Seed used for dealing, when the game was started from one.
  final int? seed;

  /// Set for daily games (`YYYY-MM-DD`).
  final String? dailyKey;

  bool get isDaily => dailyKey != null;

  bool get canContinue => continuesUsed < maxContinues;

  /// True once no remaining tray piece fits anywhere.
  bool get isGameOver {
    final remaining = [for (final p in tray) ?p];
    if (remaining.isEmpty) return false;
    return remaining.every((p) => !board.canPlaceAnywhere(p));
  }

  int get trayRemaining => tray.where((p) => p != null).length;

  /// A fresh classic game.
  factory BlockGame.classic({int? seed}) {
    final s = seed ?? _randomSeed();
    return BlockGame(seed: s, random: SeededRandom(s));
  }

  /// Today's daily game (same seed for every player on [today]).
  factory BlockGame.daily(DateTime today) {
    final key = DailyPuzzle.dateKey(today);
    final seed = DailyPuzzle.seedFor(gameId, today);
    return BlockGame(
      seed: seed,
      dailyKey: key,
      random: SeededRandom(seed),
    );
  }

  static int _randomSeed() =>
      math.Random().nextInt(0x7FFFFFFF) ^ DateTime.now().microsecondsSinceEpoch;

  /// Fills empty tray slots with random catalog pieces. Called when the
  /// tray is empty after a move, and when a new game starts.
  void dealTray() {
    for (var i = 0; i < tray.length; i++) {
      if (tray[i] == null) {
        tray[i] = PieceCatalog.all[_random.nextInt(PieceCatalog.all.length)];
      }
    }
  }

  /// Replaces the whole tray with three new pieces.
  void dealFreshTray() {
    for (var i = 0; i < tray.length; i++) {
      tray[i] = PieceCatalog.all[_random.nextInt(PieceCatalog.all.length)];
    }
  }

  /// Drops the tray piece at [trayIndex] onto the board at ([row], [col]).
  /// Returns null if the index is empty or the drop is illegal.
  PlacementResult? placePiece(int trayIndex, int row, int col) {
    if (trayIndex < 0 || trayIndex >= tray.length) return null;
    final piece = tray[trayIndex];
    if (piece == null) return null;
    final result = board.place(piece, row, col, comboBefore: combo);
    if (result == null) return null;
    tray[trayIndex] = null;
    score += result.score.points;
    combo = result.comboAfter;
    if (tray.every((p) => p == null)) {
      dealTray();
    }
    return result;
  }

  /// After game over: clears some filled cells, deals a fresh tray, and
  /// spends the one continue. Returns false if none remain.
  bool useContinue() {
    if (!canContinue || !isGameOver) return false;
    continuesUsed++;
    combo = 0;
    // Clear about a quarter of what is filled, at least 8 cells when possible.
    final target = math.max(8, board.filledCount ~/ 4);
    board.clearRandomFilled(target, _random.nextInt);
    dealFreshTray();
    // If the new tray still can not fit (very full board), clear more.
    var guard = 0;
    while (isGameOver && board.filledCount > 0 && guard < 5) {
      board.clearRandomFilled(8, _random.nextInt);
      dealFreshTray();
      guard++;
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
    'board': board.toList(),
    'tray': [
      for (final p in tray) p?.toJson(),
    ],
    'score': score,
    'combo': combo,
    'continuesUsed': continuesUsed,
    'seed': seed,
    'dailyKey': dailyKey,
  };

  static BlockGame? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final boardList = json['board'];
    if (boardList is! List) return null;
    final values = <int>[
      for (final v in boardList) (v as num).toInt(),
    ];
    if (values.length != BlockBoard.size * BlockBoard.size) return null;

    final trayJson = json['tray'];
    if (trayJson is! List || trayJson.length != traySize) return null;
    final tray = <BlockPiece?>[
      for (final entry in trayJson)
        entry is Map<String, dynamic> ? BlockPiece.fromJson(entry) : null,
    ];
    // A save that named an unknown piece is unusable.
    for (var i = 0; i < trayJson.length; i++) {
      if (trayJson[i] != null && tray[i] == null) return null;
    }

    final seed = json['seed'] as int?;
    return BlockGame(
      board: BlockBoard.fromList(values),
      tray: tray,
      score: (json['score'] as int?) ?? 0,
      combo: (json['combo'] as int?) ?? 0,
      continuesUsed: (json['continuesUsed'] as int?) ?? 0,
      seed: seed,
      dailyKey: json['dailyKey'] as String?,
      // Keep dealing deterministic when a seed was saved.
      random: seed != null ? SeededRandom(seed ^ 0xA5A5A5A5) : math.Random(),
    );
  }
}
