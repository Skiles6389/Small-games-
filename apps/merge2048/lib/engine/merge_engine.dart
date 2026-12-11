import 'dart:math' as math;

import 'board_size.dart';
import 'direction.dart';
import 'tile.dart';

/// Pure 2048 rules on an N×N grid. No Flutter.
class MergeEngine {
  MergeEngine({
    required this.size,
    List<Tile>? tiles,
    this.score = 0,
    this.bestTile = 0,
    this.won = false,
    this.keepGoing = false,
    this.freeUndosLeft = 1,
    this.nextId = 1,
    math.Random? random,
  })  : tiles = tiles ?? [],
        _random = random ?? math.Random();

  final BoardSize size;
  final List<Tile> tiles;
  final math.Random _random;

  int score;
  int bestTile;
  bool won;
  bool keepGoing;
  int freeUndosLeft;
  int nextId;

  int get side => size.side;
  int get cellCount => side * side;

  bool get isEmpty => tiles.isEmpty;

  /// True when no swipe can change the board.
  bool get isGameOver {
    if (tiles.length < cellCount) return false;
    final grid = _grid();
    for (var r = 0; r < side; r++) {
      for (var c = 0; c < side; c++) {
        final v = grid[r][c]!.value;
        if (c + 1 < side && grid[r][c + 1]!.value == v) return false;
        if (r + 1 < side && grid[r + 1][c]!.value == v) return false;
      }
    }
    return true;
  }

  /// Show the "you made 2048" overlay once, until the player keeps going.
  bool get showWinPrompt => won && !keepGoing && !isGameOver;

  factory MergeEngine.newGame({
    BoardSize size = BoardSize.classic,
    int? seed,
  }) {
    final random = seed == null ? math.Random() : math.Random(seed);
    final engine = MergeEngine(size: size, random: random);
    engine.spawnTile();
    engine.spawnTile();
    return engine;
  }

  List<List<Tile?>> _grid() {
    final grid = List.generate(side, (_) => List<Tile?>.filled(side, null));
    for (final t in tiles) {
      grid[t.row][t.col] = t;
    }
    return grid;
  }

  Tile? spawnTile() {
    final empties = <(int, int)>[];
    final grid = _grid();
    for (var r = 0; r < side; r++) {
      for (var c = 0; c < side; c++) {
        if (grid[r][c] == null) empties.add((r, c));
      }
    }
    if (empties.isEmpty) return null;
    final (row, col) = empties[_random.nextInt(empties.length)];
    final value = _random.nextDouble() < 0.9 ? 2 : 4;
    final tile = Tile(id: nextId++, value: value, row: row, col: col);
    tiles.add(tile);
    if (value > bestTile) bestTile = value;
    return tile;
  }

  /// Snapshot for undo.
  MergeSnapshot snapshot() => MergeSnapshot(
        size: size,
        tiles: [for (final t in tiles) t.copy()],
        score: score,
        bestTile: bestTile,
        won: won,
        keepGoing: keepGoing,
        freeUndosLeft: freeUndosLeft,
        nextId: nextId,
      );

  void restore(MergeSnapshot snap) {
    tiles
      ..clear()
      ..addAll(snap.tiles.map((t) => t.copy()));
    score = snap.score;
    bestTile = snap.bestTile;
    won = snap.won;
    keepGoing = snap.keepGoing;
    freeUndosLeft = snap.freeUndosLeft;
    nextId = snap.nextId;
  }

  MoveResult move(Direction direction) {
    final before = [
      for (final t in tiles) (t.id, t.row, t.col, t.value),
    ];
    final motions = <TileMotion>[];
    var gained = 0;
    final mergedValues = <int>[];
    var reached2048 = false;

    final lines = _lines(direction);
    final nextTiles = <Tile>[];

    for (final line in lines) {
      final packed = <Tile>[];
      for (final cell in line) {
        if (cell != null) packed.add(cell);
      }
      final merged = <Tile>[];
      var i = 0;
      while (i < packed.length) {
        if (i + 1 < packed.length && packed[i].value == packed[i + 1].value) {
          final a = packed[i];
          final b = packed[i + 1];
          final value = a.value * 2;
          gained += value;
          mergedValues.add(value);
          if (value > bestTile) bestTile = value;
          if (value == 2048 && !won) {
            won = true;
            reached2048 = true;
          }
          final (row, col) = _target(direction, line, merged.length);
          final tile = Tile(
            id: nextId++,
            value: value,
            row: row,
            col: col,
            mergedFrom: [a.id, b.id],
          );
          merged.add(tile);
          motions.add(
            TileMotion(
              id: tile.id,
              value: value,
              fromRow: a.row,
              fromCol: a.col,
              toRow: row,
              toCol: col,
              merged: true,
              mergedFrom: [a.id, b.id],
            ),
          );
          // Also record the absorbed tiles sliding into the merge cell.
          motions.add(
            TileMotion(
              id: a.id,
              value: a.value,
              fromRow: a.row,
              fromCol: a.col,
              toRow: row,
              toCol: col,
            ),
          );
          motions.add(
            TileMotion(
              id: b.id,
              value: b.value,
              fromRow: b.row,
              fromCol: b.col,
              toRow: row,
              toCol: col,
            ),
          );
          i += 2;
        } else {
          final src = packed[i];
          final (row, col) = _target(direction, line, merged.length);
          final tile = Tile(
            id: src.id,
            value: src.value,
            row: row,
            col: col,
          );
          merged.add(tile);
          motions.add(
            TileMotion(
              id: tile.id,
              value: tile.value,
              fromRow: src.row,
              fromCol: src.col,
              toRow: row,
              toCol: col,
            ),
          );
          i += 1;
        }
      }
      nextTiles.addAll(merged);
    }

    // Did anything actually change?
    final after = [
      for (final t in nextTiles) (t.id, t.row, t.col, t.value),
    ];
    final changed = !_sameLayout(before, after);
    if (!changed) {
      return const MoveResult(
        moved: false,
        scoreGained: 0,
        motions: [],
        mergedValues: [],
      );
    }

    tiles
      ..clear()
      ..addAll(nextTiles);
    score += gained;

    final spawned = spawnTile();
    if (spawned != null) {
      motions.add(
        TileMotion(
          id: spawned.id,
          value: spawned.value,
          fromRow: spawned.row,
          fromCol: spawned.col,
          toRow: spawned.row,
          toCol: spawned.col,
          spawned: true,
        ),
      );
    }

    return MoveResult(
      moved: true,
      scoreGained: gained,
      motions: motions,
      mergedValues: mergedValues,
      reached2048: reached2048,
    );
  }

  bool _sameLayout(
    List<(int, int, int, int)> a,
    List<(int, int, int, int)> b,
  ) {
    if (a.length != b.length) return false;
    final sa = [...a]..sort((x, y) => x.$1.compareTo(y.$1));
    final sb = [...b]..sort((x, y) => x.$1.compareTo(y.$1));
    for (var i = 0; i < sa.length; i++) {
      if (sa[i] != sb[i]) return false;
    }
    return true;
  }

  /// Lines of cells in traversal order for [direction].
  List<List<Tile?>> _lines(Direction direction) {
    final grid = _grid();
    final lines = <List<Tile?>>[];
    switch (direction) {
      case Direction.left:
        for (var r = 0; r < side; r++) {
          lines.add([for (var c = 0; c < side; c++) grid[r][c]]);
        }
      case Direction.right:
        for (var r = 0; r < side; r++) {
          lines.add([for (var c = side - 1; c >= 0; c--) grid[r][c]]);
        }
      case Direction.up:
        for (var c = 0; c < side; c++) {
          lines.add([for (var r = 0; r < side; r++) grid[r][c]]);
        }
      case Direction.down:
        for (var c = 0; c < side; c++) {
          lines.add([for (var r = side - 1; r >= 0; r--) grid[r][c]]);
        }
    }
    return lines;
  }

  (int, int) _target(Direction direction, List<Tile?> line, int index) {
    switch (direction) {
      case Direction.left:
        return (_lineRow(line) ?? 0, index);
      case Direction.right:
        return (_lineRow(line) ?? 0, side - 1 - index);
      case Direction.up:
        return (index, _lineCol(line) ?? 0);
      case Direction.down:
        return (side - 1 - index, _lineCol(line) ?? 0);
    }
  }

  int? _lineRow(List<Tile?> line) {
    for (final t in line) {
      if (t != null) return t.row;
    }
    return null;
  }

  int? _lineCol(List<Tile?> line) {
    for (final t in line) {
      if (t != null) return t.col;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'size': size.id,
        'tiles': [for (final t in tiles) t.toJson()],
        'score': score,
        'bestTile': bestTile,
        'won': won,
        'keepGoing': keepGoing,
        'freeUndosLeft': freeUndosLeft,
        'nextId': nextId,
      };

  static MergeEngine? fromJson(Map<String, dynamic>? json, {math.Random? random}) {
    if (json == null) return null;
    final sizeId = json['size'] as String? ?? BoardSize.classic.id;
    BoardSize? size;
    for (final s in BoardSize.values) {
      if (s.id == sizeId) size = s;
    }
    if (size == null) return null;
    final tilesJson = json['tiles'];
    if (tilesJson is! List) return null;
    final tiles = <Tile>[];
    for (final entry in tilesJson) {
      if (entry is! Map) return null;
      tiles.add(Tile.fromJson(Map<String, dynamic>.from(entry)));
    }
    for (final t in tiles) {
      if (t.row < 0 || t.col < 0 || t.row >= size.side || t.col >= size.side) {
        return null;
      }
      if (t.value < 2 || (t.value & (t.value - 1)) != 0) return null;
    }
    return MergeEngine(
      size: size,
      tiles: tiles,
      score: (json['score'] as num?)?.toInt() ?? 0,
      bestTile: (json['bestTile'] as num?)?.toInt() ?? 0,
      won: json['won'] as bool? ?? false,
      keepGoing: json['keepGoing'] as bool? ?? false,
      freeUndosLeft: (json['freeUndosLeft'] as num?)?.toInt() ?? 0,
      nextId: (json['nextId'] as num?)?.toInt() ?? (tiles.length + 1),
      random: random,
    );
  }
}

/// Immutable undo checkpoint.
class MergeSnapshot {
  const MergeSnapshot({
    required this.size,
    required this.tiles,
    required this.score,
    required this.bestTile,
    required this.won,
    required this.keepGoing,
    required this.freeUndosLeft,
    required this.nextId,
  });

  final BoardSize size;
  final List<Tile> tiles;
  final int score;
  final int bestTile;
  final bool won;
  final bool keepGoing;
  final int freeUndosLeft;
  final int nextId;
}
