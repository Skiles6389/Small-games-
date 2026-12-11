import 'klondike.dart';

/// Lightweight search: prefers foundation builds, then revealing moves, then
/// draws. Used to bias daily deals toward ones a greedy player can finish.
///
/// This is **not** a complete Klondike solver. Deals it rejects may still be
/// winnable; deals it accepts are winnable under this policy. When no seed
/// passes in the budget, the daily deal falls back to the plain date seed
/// (not guaranteed winnable).
bool isGreedyWinnable(KlondikeGame start, {int maxMoves = 120}) {
  final game = start.copy();
  // Thoughtful: reveal everything so the heuristic can plan.
  for (final pile in game.tableau) {
    for (final c in pile) {
      c.faceUp = true;
    }
  }
  for (final c in game.stock) {
    c.faceUp = false;
  }

  var stuck = 0;
  for (var step = 0; step < maxMoves && !game.isWon; step++) {
    final hint = game.hint();
    if (hint == null) {
      stuck++;
      if (stuck > 2) return false;
      continue;
    }
    stuck = 0;
    if (!game.applyMove(hint)) return false;
  }
  return game.isWon;
}

/// Tries [baseSeed] .. baseSeed+[attempts) for a greedy-winnable Draw-1 deal.
int? findWinnableDailySeed(int baseSeed, {int attempts = 8}) {
  for (var i = 0; i < attempts; i++) {
    final seed = (baseSeed + i) & 0x7FFFFFFF;
    final game = KlondikeGame.deal(seed: seed);
    if (isGreedyWinnable(game)) return seed;
  }
  return null;
}
