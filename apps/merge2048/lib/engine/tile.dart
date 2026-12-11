/// One gem on the board. [id] is stable across a move so the UI can slide it.
class Tile {
  Tile({
    required this.id,
    required this.value,
    required this.row,
    required this.col,
    this.mergedFrom,
  });

  final int id;
  final int value;
  int row;
  int col;

  /// When this tile was just created by a merge, the two parent ids.
  final List<int>? mergedFrom;

  Tile copy() => Tile(
        id: id,
        value: value,
        row: row,
        col: col,
        mergedFrom: mergedFrom == null ? null : List<int>.from(mergedFrom!),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'value': value,
        'row': row,
        'col': col,
      };

  static Tile fromJson(Map<String, dynamic> json) => Tile(
        id: (json['id'] as num).toInt(),
        value: (json['value'] as num).toInt(),
        row: (json['row'] as num).toInt(),
        col: (json['col'] as num).toInt(),
      );
}

/// How one tile moved (or appeared) during a swipe, for animation.
class TileMotion {
  const TileMotion({
    required this.id,
    required this.value,
    required this.fromRow,
    required this.fromCol,
    required this.toRow,
    required this.toCol,
    this.merged = false,
    this.spawned = false,
    this.mergedFrom = const [],
  });

  final int id;
  final int value;
  final int fromRow;
  final int fromCol;
  final int toRow;
  final int toCol;
  final bool merged;
  final bool spawned;
  final List<int> mergedFrom;

  bool get moved => fromRow != toRow || fromCol != toCol;
}

/// Result of one swipe.
class MoveResult {
  const MoveResult({
    required this.moved,
    required this.scoreGained,
    required this.motions,
    required this.mergedValues,
    this.reached2048 = false,
  });

  final bool moved;
  final int scoreGained;
  final List<TileMotion> motions;
  final List<int> mergedValues;
  final bool reached2048;
}
