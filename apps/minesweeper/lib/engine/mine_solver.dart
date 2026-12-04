import 'dart:typed_data';

import 'mine_board.dart';
import 'sea_grid.dart';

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
    final reasoning = MineReasoning(
      SeaGrid(board.columns, board.rows),
      List<bool>.of(board.mines),
      start: board.ship,
      pairLogic: pairLogic,
    )..run();
    return SolveResult(cleared: reasoning.cleared, total: board.safeCount);
  }
}

/// The solver at work on one layout of mines: what it has cleared and
/// marked so far, and the numbers it still has to think about.
///
/// It only looks again at a number when something next to it changed, so
/// a big sea costs little more than a small one. The order it works in
/// makes no difference to where it ends up: each of its three rules only
/// ever adds to what is known.
///
/// The generator may move a mine between two cells the solver knows
/// nothing about yet ([moveMine]) and let it carry on.
class MineReasoning {
  MineReasoning(
    this.grid,
    this.mines, {
    required Iterable<int> start,
    required this.pairLogic,
  }) : counts = Int8List(grid.cells),
       _need = Int8List(grid.cells),
       _closed = Int8List(grid.cells),
       open = Uint8List(grid.cells),
       marked = Uint8List(grid.cells),
       _waiting = Uint8List(grid.cells),
       _waitingPair = Uint8List(grid.cells) {
    for (var i = 0; i < grid.cells; i++) {
      final around = grid.neighbours[i];
      _closed[i] = around.length;
      if (!mines[i]) continue;
      mineCount++;
      for (final n in around) {
        counts[n]++;
        _need[n]++;
      }
    }
    _clear(start);
  }

  final SeaGrid grid;

  /// True where there is a mine.
  final List<bool> mines;
  final bool pairLogic;

  /// How many mines touch each cell.
  final Int8List counts;

  /// 1 where the water is known to be clear, and has been opened.
  final Uint8List open;

  /// 1 where a mine is known to be.
  final Uint8List marked;

  /// For each cell: the mines around it that are not marked yet, and the
  /// cells around it that are neither open nor marked.
  final Int8List _need;
  final Int8List _closed;

  /// Open numbers to look at again, one at a time and in pairs.
  final List<int> _queue = [];
  final List<int> _pairQueue = [];
  final Uint8List _waiting;
  final Uint8List _waitingPair;

  int mineCount = 0;

  /// Safe cells opened so far.
  int cleared = 0;
  int markedCount = 0;

  int get safeCount => grid.cells - mineCount;
  bool get solved => cleared == safeCount;

  /// True if [i] is neither open nor marked.
  bool isUnknown(int i) => open[i] == 0 && marked[i] == 0;

  /// True if [i] is an open number with cells around it still unknown.
  bool isFrontier(int i) => open[i] == 1 && _closed[i] > 0;

  /// The mines around [i] that are not marked yet.
  int needs(int i) => _need[i];

  /// The cells around [i] that are neither open nor marked.
  List<int> unknownAround(int i) => [
    for (final n in grid.neighbours[i])
      if (open[n] == 0 && marked[n] == 0) n,
  ];

  void _lookAgain(int i) {
    if (open[i] == 0 || _closed[i] == 0) return;
    if (_waiting[i] == 0) {
      _waiting[i] = 1;
      _queue.add(i);
    }
    if (pairLogic && _waitingPair[i] == 0) {
      _waitingPair[i] = 1;
      _pairQueue.add(i);
    }
  }

  /// Opens [starts] and, wherever a cell touches no mine, the water
  /// around it.
  void _clear(Iterable<int> starts) {
    final stack = [
      for (final s in starts)
        if (open[s] == 0 && marked[s] == 0) s,
    ];
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      if (open[i] == 1) continue;
      assert(!mines[i], 'the solver opened a mine');
      open[i] = 1;
      cleared++;
      final around = grid.neighbours[i];
      for (final n in around) {
        _closed[n]--;
        _lookAgain(n);
      }
      _lookAgain(i);
      if (counts[i] == 0) {
        for (final n in around) {
          if (open[n] == 0) stack.add(n);
        }
      }
    }
  }

  void _mark(int i) {
    if (marked[i] == 1) return;
    assert(mines[i], 'the solver marked clear water');
    marked[i] = 1;
    markedCount++;
    for (final n in grid.neighbours[i]) {
      _closed[n]--;
      _need[n]--;
      _lookAgain(n);
    }
  }

  /// Reasons until nothing more can be worked out.
  void run() {
    while (!solved) {
      if (_queue.isNotEmpty) {
        _oneNumber(_queue.removeLast());
      } else if (_pairQueue.isNotEmpty) {
        _twoNumbers(_pairQueue.removeLast());
      } else if (!_countWhatIsLeft()) {
        return;
      }
    }
  }

  // 1. One number at a time.
  void _oneNumber(int i) {
    _waiting[i] = 0;
    if (!isFrontier(i)) return;
    if (_need[i] == 0) {
      _clear(unknownAround(i));
    } else if (_need[i] == _closed[i]) {
      unknownAround(i).forEach(_mark);
    }
  }

  // 2. Two numbers compared.
  void _twoNumbers(int a) {
    _waitingPair[a] = 0;
    if (!isFrontier(a)) return;
    for (final b in grid.near[a]) {
      if (!isFrontier(b)) continue;
      if (_compare(a, b) || _compare(b, a)) {
        // Something moved: the single numbers come first again.
        _lookAgain(a);
        return;
      }
    }
  }

  bool _compare(int a, int b) {
    final aroundA = unknownAround(a);
    final aroundB = unknownAround(b);
    final onlyA = [
      for (final c in aroundA)
        if (!aroundB.contains(c)) c,
    ];
    if (onlyA.length == aroundA.length) return false; // nothing shared
    final onlyB = [
      for (final c in aroundB)
        if (!aroundA.contains(c)) c,
    ];
    if (onlyA.isEmpty && onlyB.isEmpty) return false;
    if (_need[a] - _need[b] != onlyA.length) return false;
    onlyA.forEach(_mark);
    _clear(onlyB);
    return true;
  }

  // 3. Counting what is left.
  bool _countWhatIsLeft() {
    final unknown = grid.cells - cleared - markedCount;
    if (unknown == 0) return false;
    final minesLeft = mineCount - markedCount;
    if (minesLeft != 0 && minesLeft != unknown) return false;
    final cells = [
      for (var i = 0; i < grid.cells; i++)
        if (open[i] == 0 && marked[i] == 0) i,
    ];
    if (minesLeft == 0) {
      _clear(cells);
    } else {
      cells.forEach(_mark);
    }
    return true;
  }

  /// Moves a mine from [from] to [to]. Both must be cells the solver
  /// knows nothing about yet, so nothing it has worked out stops being
  /// true; only the numbers next to them change.
  void moveMine(int from, int to) {
    assert(mines[from] && !mines[to]);
    assert(isUnknown(from) && isUnknown(to));
    mines[from] = false;
    mines[to] = true;
    for (final n in grid.neighbours[from]) {
      counts[n]--;
      _need[n]--;
      _lookAgain(n);
    }
    for (final n in grid.neighbours[to]) {
      counts[n]++;
      _need[n]++;
      _lookAgain(n);
    }
  }
}
