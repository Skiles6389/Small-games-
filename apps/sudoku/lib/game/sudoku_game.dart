import 'dart:math' as math;

import '../engine/sudoku_puzzle.dart';
import '../engine/sudoku_solver.dart';

/// One cell's state before a move, so the move can be undone.
class _CellSnapshot {
  const _CellSnapshot(this.index, this.value, this.notes);

  final int index;
  final int value;
  final int notes;
}

/// The rules and state of a game in progress. Plain Dart (no Flutter), so it
/// is easy to unit test.
///
/// Notes are stored as bit masks: bit `d` set means "pencil mark d".
class SudokuGame {
  SudokuGame(this.puzzle, {int mistakeLimit = 0})
    : _mistakeLimit = mistakeLimit,
      _mistakesAllowed = mistakeLimit,
      values = List<int>.of(puzzle.givens),
      notes = List<int>.filled(81, 0),
      fixed = [for (final v in puzzle.givens) v != 0];

  final SudokuPuzzle puzzle;

  /// How many mistakes end this game (0 = no limit). Follows the player's
  /// setting; see [setMistakeLimit].
  int get mistakeLimit => _mistakeLimit;
  int _mistakeLimit;
  int _mistakesAllowed;

  /// Current digit in every cell (0 = empty).
  final List<int> values;

  /// Pencil marks in every cell.
  final List<int> notes;

  /// Cells the player can't change: the starting numbers and hint reveals.
  final List<bool> fixed;

  int elapsedSeconds = 0;
  int mistakes = 0;
  int hintsUsed = 0;

  /// How many extra lives one attempt at a puzzle may use.
  static const maxExtraLives = 1;

  /// Extra lives used so far. Each one allows one more mistake.
  int extraLivesUsed = 0;

  final List<List<_CellSnapshot>> _history = [];

  List<int> get solution => puzzle.solution;

  bool get canUndo => _history.isNotEmpty;

  bool get isSolved {
    for (var i = 0; i < 81; i++) {
      if (values[i] != solution[i]) return false;
    }
    return true;
  }

  /// How many mistakes end the game right now: normally the limit, plus
  /// one for each extra life used. 0 when there is no limit.
  int get mistakesAllowed => _mistakesAllowed;

  /// Switches the limit on, off or to another number part-way through a
  /// game. Every mistake already made counts, but switching it on never
  /// ends the game on the spot: there is always at least one mistake left.
  /// A game that is already over stays over. Returns true if it changed.
  bool setMistakeLimit(int limit) {
    if (limit == _mistakeLimit || isFailed) return false;
    _mistakeLimit = limit;
    _mistakesAllowed = limit <= 0
        ? 0
        : math.max(limit + extraLivesUsed, mistakes + 1);
    return true;
  }

  /// True once the allowed mistakes are used up. No more moves are accepted
  /// until the player uses an extra life or restarts.
  bool get isFailed =>
      mistakeLimit > 0 && !isSolved && mistakes >= mistakesAllowed;

  /// True if the game is over but the extra life is still unused.
  bool get canUseExtraLife => isFailed && extraLivesUsed < maxExtraLives;

  /// Mistakes still allowed, or null when there is no limit.
  int? get mistakesLeft =>
      mistakeLimit == 0 ? null : math.max(0, mistakesAllowed - mistakes);

  bool isGiven(int i) => puzzle.givens[i] != 0;

  bool isRevealed(int i) => fixed[i] && !isGiven(i);

  bool isWrong(int i) => values[i] != 0 && values[i] != solution[i];

  bool hasNote(int i, int digit) => notes[i] & (1 << digit) != 0;

  /// How many cells hold [digit] correctly. Used to grey out finished digits.
  int correctCount(int digit) {
    var n = 0;
    for (var i = 0; i < 81; i++) {
      if (values[i] == digit && solution[i] == digit) n++;
    }
    return n;
  }

  /// How many cells hold [digit], right or wrong.
  int placedCount(int digit) => values.where((v) => v == digit).length;

  /// Cells that break the rules on sight: their digit appears again in the
  /// same row, column or box. (This never looks at the solution.)
  Set<int> conflicts() {
    final result = <int>{};
    for (var i = 0; i < 81; i++) {
      final v = values[i];
      if (v == 0) continue;
      for (final p in SudokuSolver.peers[i]) {
        if (values[p] == v) {
          result.add(i);
          break;
        }
      }
    }
    return result;
  }

  /// Puts [digit] in cell [i]. When [autoRemoveNotes] is on, the same pencil
  /// mark is cleared from the cell's row, column and box.
  /// Returns false if nothing changed.
  bool enterDigit(int i, int digit, {bool autoRemoveNotes = true}) {
    if (fixed[i] || values[i] == digit) return false;
    final changes = <_CellSnapshot>[_snapshot(i)];
    values[i] = digit;
    notes[i] = 0;
    if (autoRemoveNotes) {
      final bit = 1 << digit;
      for (final p in SudokuSolver.peers[i]) {
        if (notes[p] & bit != 0) {
          changes.add(_snapshot(p));
          notes[p] &= ~bit;
        }
      }
    }
    if (digit != solution[i]) mistakes++;
    _history.add(changes);
    return true;
  }

  /// Adds or removes pencil mark [digit] in an empty cell.
  bool toggleNote(int i, int digit) {
    if (fixed[i] || values[i] != 0) return false;
    _history.add([_snapshot(i)]);
    notes[i] ^= 1 << digit;
    return true;
  }

  /// How many empty cells one Auto notes use fills.
  static const autoNotesCount = 4;

  /// True when at least one empty cell still needs notes filled in.
  bool get canAutoFillNotes {
    for (var i = 0; i < 81; i++) {
      if (values[i] != 0) continue;
      if (notes[i] != SudokuSolver.candidatesMask(values, i)) return true;
    }
    return false;
  }

  /// Pencils candidates into up to [autoNotesCount] random empty cells,
  /// preferring cells with no notes yet. One undo takes the whole fill
  /// back. Returns false if nothing changed. Does not touch [hintsUsed];
  /// the controller records the hint spend after payment.
  bool autoFillNotes({math.Random? random}) {
    final preferred = <int>[];
    final other = <int>[];
    for (var i = 0; i < 81; i++) {
      if (values[i] != 0) continue;
      final candidates = SudokuSolver.candidatesMask(values, i);
      if (notes[i] == candidates) continue;
      (notes[i] == 0 ? preferred : other).add(i);
    }
    if (preferred.isEmpty && other.isEmpty) return false;

    final rng = random ?? math.Random();
    preferred.shuffle(rng);
    other.shuffle(rng);
    final picks = <int>[
      ...preferred.take(autoNotesCount),
      if (preferred.length < autoNotesCount)
        ...other.take(autoNotesCount - preferred.length),
    ];

    final changes = <_CellSnapshot>[];
    for (final i in picks) {
      changes.add(_snapshot(i));
      notes[i] = SudokuSolver.candidatesMask(values, i);
    }
    _history.add(changes);
    return true;
  }

  /// Clears the digit or notes in cell [i].
  bool erase(int i) {
    if (fixed[i] || (values[i] == 0 && notes[i] == 0)) return false;
    _history.add([_snapshot(i)]);
    values[i] = 0;
    notes[i] = 0;
    return true;
  }

  /// Reverts the last move. Cells revealed by a hint stay revealed.
  bool undo() {
    if (_history.isEmpty) return false;
    for (final s in _history.removeLast().reversed) {
      if (fixed[s.index]) continue;
      values[s.index] = s.value;
      notes[s.index] = s.notes;
    }
    return true;
  }

  /// Picks the cell a hint should reveal: [preferred] if it is empty or
  /// wrong, otherwise the first empty-or-wrong cell. Null if solved.
  int? hintTarget(int? preferred) {
    bool needsHelp(int i) => !fixed[i] && values[i] != solution[i];
    if (preferred != null && needsHelp(preferred)) return preferred;
    for (var i = 0; i < 81; i++) {
      if (needsHelp(i)) return i;
    }
    return null;
  }

  /// Fills cell [i] with its correct digit and locks it.
  void reveal(int i) {
    values[i] = solution[i];
    notes[i] = 0;
    fixed[i] = true;
    final bit = 1 << solution[i];
    for (final p in SudokuSolver.peers[i]) {
      notes[p] &= ~bit;
    }
    hintsUsed++;
  }

  /// Uses the extra life: one more mistake is allowed and the same board
  /// carries on. There is only one per attempt, so a second call (or a call
  /// while the game is not over) does nothing. Returns true if it was used.
  bool useExtraLife() {
    if (!canUseExtraLife) return false;
    extraLivesUsed++;
    _mistakesAllowed++;
    return true;
  }

  /// Back to the starting numbers: progress, notes, hints, mistakes and the
  /// clock are all cleared. The new attempt plays by [mistakeLimit] if one
  /// is given (the player's setting may have changed since the first try).
  void restart({int? mistakeLimit}) {
    for (var i = 0; i < 81; i++) {
      values[i] = puzzle.givens[i];
      notes[i] = 0;
      fixed[i] = puzzle.givens[i] != 0;
    }
    _history.clear();
    elapsedSeconds = 0;
    mistakes = 0;
    hintsUsed = 0;
    // Starting over is a new attempt, so the extra life is back too.
    extraLivesUsed = 0;
    _mistakeLimit = mistakeLimit ?? _mistakeLimit;
    _mistakesAllowed = _mistakeLimit;
  }

  _CellSnapshot _snapshot(int i) => _CellSnapshot(i, values[i], notes[i]);

  // ---- Saving -------------------------------------------------------------

  Map<String, dynamic> toJson() => {
    'version': 1,
    'puzzle': puzzle.toJson(),
    'values': values.join(),
    'notes': notes,
    'fixed': [
      for (var i = 0; i < 81; i++)
        if (fixed[i] && !isGiven(i)) i,
    ],
    'elapsed': elapsedSeconds,
    'mistakes': mistakes,
    'hints': hintsUsed,
    'limit': mistakeLimit,
    'allowed': mistakesAllowed,
    'chances': extraLivesUsed,
  };

  /// Restores a saved game. Undo history is not saved. Returns null if the
  /// data is missing or damaged.
  static SudokuGame? fromJson(Map<String, dynamic>? json) {
    if (json == null || json['version'] != 1) return null;
    try {
      // 'limit' and 'chances' are missing in saves made before mistake
      // limits existed, 'allowed' in saves made before the limit could
      // change part-way through a game.
      final game = SudokuGame(
        SudokuPuzzle.fromJson(json['puzzle'] as Map<String, dynamic>),
        mistakeLimit: (json['limit'] as int?) ?? 0,
      );
      final values = json['values'] as String;
      final notes = (json['notes'] as List).cast<int>();
      if (values.length != 81 || notes.length != 81) return null;
      for (var i = 0; i < 81; i++) {
        if (!game.fixed[i]) {
          game.values[i] = values.codeUnitAt(i) - 0x30;
          game.notes[i] = notes[i];
        }
      }
      for (final i in (json['fixed'] as List).cast<int>()) {
        game.fixed[i] = true;
        game.values[i] = game.solution[i];
      }
      game.elapsedSeconds = json['elapsed'] as int;
      game.mistakes = json['mistakes'] as int;
      game.hintsUsed = json['hints'] as int;
      game.extraLivesUsed = (json['chances'] as int?) ?? 0;
      game._mistakesAllowed =
          (json['allowed'] as int?) ?? game.mistakeLimit + game.extraLivesUsed;
      return game;
    } on Object {
      return null;
    }
  }
}
