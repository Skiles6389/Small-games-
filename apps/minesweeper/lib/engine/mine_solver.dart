import 'mine_board.dart';

/// What [MineSolver.solve] found.
class SolveResult {
  const SolveResult({required this.cleared, required this.total});

  /// Safe cells the solver could open without guessing.
  final int cleared;

  /// Safe cells on the board.
  final int total;

  bool get solved => cleared == total;
}

/// Plays a board the way a careful player would, starting from the ship,
/// and never guesses. The generator uses it to hand out only boards that
/// can be finished by reasoning.
///
/// It knows three things:
///
/// 1. One number at a time: if a number already has all its mines marked,
///    the rest of its neighbours are safe; if it needs exactly as many
///    mines as it has closed neighbours, they are all mines.
/// 2. Two numbers compared (only with `pairLogic`): if one number needs
///    more mines than another by exactly the count of cells only it
///    touches, those cells are all mines and the cells only the other
///    touches are all safe.
/// 3. Counting: when the mines still unmarked equal the closed cells left,
///    they are all mines; when none are left, everything closed is safe.
///
/// It looks at the mines only to open a cell it has already proven safe.
class MineSolver {
  const MineSolver._();

  static SolveResult solve(MineBoard board, {required bool pairLogic}) {
    final cells = board.cells;
    final open = List<bool>.filled(cells, false);
    final marked = List<bool>.filled(cells, false);
    var cleared = 0;
    var markedCount = 0;

    void reveal(Iterable<int> starts) {
      for (final i in board.flood(starts, blocked: (n) => open[n])) {
        if (!open[i]) {
          open[i] = true;
          cleared++;
        }
      }
    }

    void mark(int i) {
      if (!marked[i]) {
        marked[i] = true;
        markedCount++;
      }
    }

    reveal(board.ship);

    List<int> closedAround(int i) => [
      for (final n in board.neighbours[i])
        if (!open[n] && !marked[n]) n,
    ];
    int needs(int i) =>
        board.counts[i] - board.neighbours[i].where((n) => marked[n]).length;

    var progress = true;
    while (progress && cleared < board.safeCount) {
      progress = false;

      // 1. One number at a time.
      for (var i = 0; i < cells; i++) {
        if (!open[i] || board.counts[i] == 0) continue;
        final closed = closedAround(i);
        if (closed.isEmpty) continue;
        final need = needs(i);
        if (need == 0) {
          reveal(closed);
          progress = true;
        } else if (need == closed.length) {
          closed.forEach(mark);
          progress = true;
        }
      }
      if (progress) continue;

      // 2. Two numbers compared.
      if (pairLogic) {
        final numbered = [
          for (var i = 0; i < cells; i++)
            if (open[i] && board.counts[i] != 0 && closedAround(i).isNotEmpty)
              i,
        ];
        for (final a in numbered) {
          final closedA = closedAround(a);
          if (closedA.isEmpty) continue;
          for (final b in numbered) {
            if (a == b || board.distance(a, b) > 2) continue;
            final closedB = closedAround(b);
            final onlyA = [
              for (final c in closedA)
                if (!closedB.contains(c)) c,
            ];
            if (onlyA.length == closedA.length) continue; // nothing shared
            final onlyB = [
              for (final c in closedB)
                if (!closedA.contains(c)) c,
            ];
            if (onlyA.isEmpty && onlyB.isEmpty) continue;
            if (needs(a) - needs(b) == onlyA.length) {
              onlyA.forEach(mark);
              reveal(onlyB);
              progress = true;
              break;
            }
          }
          if (progress) break;
        }
        if (progress) continue;
      }

      // 3. Counting what is left.
      final closed = [
        for (var i = 0; i < cells; i++)
          if (!open[i] && !marked[i]) i,
      ];
      final minesLeft = board.mineCount - markedCount;
      if (closed.isNotEmpty) {
        if (minesLeft == 0) {
          reveal(closed);
          progress = true;
        } else if (minesLeft == closed.length) {
          closed.forEach(mark);
          progress = true;
        }
      }
    }
    return SolveResult(cleared: cleared, total: board.safeCount);
  }
}
