import 'package:flutter/foundation.dart';

import '../storage/key_value_store.dart';
import 'daily_puzzle.dart';

/// Remembers which daily puzzles the player finished, and counts how many
/// days in a row that makes.
class StreakTracker extends ChangeNotifier {
  StreakTracker(this._store, {required String gameId})
    : _key = '$gameId.streak' {
    final data = _store.getJson(_key) ?? const {};
    final days = data['days'];
    if (days is List) {
      for (final key in days) {
        final date = key is String ? DailyPuzzle.parseKey(key) : null;
        if (date != null) _days.add(DailyPuzzle.dateKey(date));
      }
    } else {
      // Saves from before the calendar only kept the last day and the streak
      // length, which is enough to rebuild that run of days.
      final last = DailyPuzzle.parseKey(data['last'] as String?);
      final streak = (data['streak'] as int?) ?? 0;
      if (last != null) {
        for (var k = 0; k < streak; k++) {
          _days.add(DailyPuzzle.dateKey(_addDays(last, -k)));
        }
      }
    }
    _best = (data['best'] as int?) ?? 0;
    final longest = _longestRun();
    if (longest > _best) _best = longest;
  }

  final KeyValueStore _store;
  final String _key;

  /// Date keys (`2026-11-24`) of every finished daily puzzle.
  final Set<String> _days = {};
  int _best = 0;

  /// The longest streak ever reached.
  int get bestStreak => _best;

  /// How many daily puzzles were finished in total.
  int get totalCompleted => _days.length;

  /// The earliest finished day, or null if there is none yet.
  DateTime? get firstCompleted {
    if (_days.isEmpty) return null;
    // Keys are zero-padded, so the smallest text is the earliest date.
    return DailyPuzzle.parseKey(
      _days.reduce((a, b) => a.compareTo(b) < 0 ? a : b),
    );
  }

  /// The streak as of [today]. It drops to 0 once a whole day is missed.
  int currentStreak(DateTime today) {
    final date = DailyPuzzle.dateOnly(today);
    if (isCompleted(date)) return _runEndingAt(date);
    return _runEndingAt(_addDays(date, -1));
  }

  bool isCompleted(DateTime day) => _days.contains(DailyPuzzle.dateKey(day));

  /// The days of the month (1-31) that were finished in [month] of [year].
  Set<int> completedDaysIn(int year, int month) => {
    for (final key in _days)
      if (DailyPuzzle.parseKey(key) case final d?
          when d.year == year && d.month == month)
        d.day,
  };

  /// Call when the daily puzzle for [day] is solved. Solving the same day
  /// twice does not count twice.
  Future<void> recordCompletion(DateTime day) async {
    final date = DailyPuzzle.dateOnly(day);
    if (!_days.add(DailyPuzzle.dateKey(date))) return;
    final run = _runThrough(date);
    if (run > _best) _best = run;
    final sorted = _days.toList()..sort();
    final last = DailyPuzzle.parseKey(sorted.last)!;
    await _store.setJson(_key, {
      'days': sorted,
      'best': _best,
      // Kept so an older version of the game can still read the streak.
      'last': sorted.last,
      'streak': _runEndingAt(last),
    });
    notifyListeners();
  }

  Future<void> reset() async {
    _days.clear();
    _best = 0;
    await _store.remove(_key);
    notifyListeners();
  }

  static DateTime _addDays(DateTime date, int days) =>
      DateTime.utc(date.year, date.month, date.day + days);

  /// Finished days in a row, counting back from (and including) [date].
  int _runEndingAt(DateTime date) {
    var run = 0;
    while (isCompleted(_addDays(date, -run))) {
      run++;
    }
    return run;
  }

  /// Length of the whole run of finished days that contains [date].
  int _runThrough(DateTime date) {
    final back = _runEndingAt(date);
    if (back == 0) return 0;
    var forward = 0;
    while (isCompleted(_addDays(date, forward + 1))) {
      forward++;
    }
    return back + forward;
  }

  /// The longest run of finished days anywhere in the history.
  int _longestRun() {
    final dates = [for (final key in _days) DailyPuzzle.parseKey(key)!]..sort();
    var longest = 0;
    var run = 0;
    DateTime? previous;
    for (final date in dates) {
      final continues =
          previous != null && DailyPuzzle.daysBetween(previous, date) == 1;
      run = continues ? run + 1 : 1;
      if (run > longest) longest = run;
      previous = date;
    }
    return longest;
  }
}
