import 'package:flutter/foundation.dart';

/// How one placement changed the score.
@immutable
class ScoreEvent {
  const ScoreEvent({
    required this.cellsPlaced,
    required this.linesCleared,
    required this.cellsCleared,
    required this.comboBefore,
    required this.points,
  });

  final int cellsPlaced;

  /// Rows plus columns that filled and cleared together.
  final int linesCleared;
  final int cellsCleared;

  /// Combo streak before this move (0 = no streak yet).
  final int comboBefore;
  final int points;

  bool get cleared => linesCleared > 0;
}

/// Points for placing [cellsPlaced] blocks and clearing [linesCleared]
/// lines (rows + columns), with a combo streak of [comboBefore].
///
/// - Every placed cell is worth 1 point.
/// - A clear pays a triangular bonus (10, 30, 60, 100…) times the combo
///   multiplier (1× on the first clear of a streak, then 2×, 3×…).
int scoreFor({
  required int cellsPlaced,
  required int linesCleared,
  required int comboBefore,
}) {
  final place = cellsPlaced;
  if (linesCleared <= 0) return place;
  final clearBonus = 10 * linesCleared * (linesCleared + 1) ~/ 2;
  final comboMult = 1 + comboBefore;
  return place + clearBonus * comboMult;
}
