import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../storage/key_value_store.dart';
import 'daily_puzzle.dart';

/// What changed when a finished daily puzzle was recorded.
@immutable
class StreakUpdate {
  const StreakUpdate({
    required this.counted,
    required this.streak,
    required this.previousStreak,
    this.freezeUsedOn,
  });

  /// False if that day had already been recorded (nothing changed).
  final bool counted;

  /// The streak including the recorded day.
  final int streak;

  /// The streak going into that day: 0 if it had been broken.
  final int previousStreak;

  /// The missed day a streak freeze was spent on, if one was needed.
  final DateTime? freezeUsedOn;

  bool get freezeUsed => freezeUsedOn != null;

  /// True when this solve made the streak longer.
  bool get increased => counted && streak > previousStreak;
}

/// Remembers which daily puzzles the player finished, and counts how many
/// days in a row that makes.
///
/// The rules:
///
/// * A day is a calendar date on the player's device. Solving that day's
///   puzzle counts once, however often or at whatever time it is solved.
/// * The streak is the number of solved days in a row, up to today or
///   yesterday (today's puzzle may still be waiting).
/// * Missing a day ends the streak, unless the player owns a streak freeze.
///   A freeze is spent automatically to cover exactly one missed day. The
///   covered day keeps the streak alive but is not counted in it.
/// * Two missed days in a row always end the streak; freezes are kept.
class StreakTracker extends ChangeNotifier {
  StreakTracker(this._store, {required String gameId})
    : _key = '$gameId.streak' {
    final data = _store.getJson(_key) ?? const {};
    final days = data['days'];
    if (days is List) {
      _days.addAll(_readKeys(days));
    } else {
      // Saves from before the calendar only kept the last day and the streak
      // length, which is enough to rebuild that run of days.
      final lastKey = data['last'];
      final last = DailyPuzzle.parseKey(lastKey is String ? lastKey : null);
      final length = data['streak'];
      final streak = length is int ? length : 0;
      if (last != null) {
        for (var k = 0; k < streak; k++) {
          _days.add(DailyPuzzle.dateKey(_addDays(last, -k)));
        }
      }
    }
    final frozen = data['frozen'];
    if (frozen is List) {
      for (final key in _readKeys(frozen)) {
        // A freeze only ever sits between two solved days.
        final date = DailyPuzzle.parseKey(key)!;
        if (!_days.contains(key) &&
            isCompleted(_addDays(date, -1)) &&
            isCompleted(_addDays(date, 1))) {
          _frozen.add(key);
        }
      }
    }
    final freezes = data['freezes'];
    _freezes = freezes is int ? math.max(0, freezes) : 0;
    final best = data['best'];
    _best = best is int ? best : 0;
    final longest = _longestRun();
    if (longest > _best) _best = longest;
  }

  final KeyValueStore _store;
  final String _key;

  /// Date keys (`2026-11-24`) of every finished daily puzzle.
  final Set<String> _days = {};

  /// Date keys of missed days that a streak freeze covered.
  final Set<String> _frozen = {};
  int _freezes = 0;
  int _best = 0;

  static Iterable<String> _readKeys(List<dynamic> raw) sync* {
    for (final key in raw) {
      final date = key is String ? DailyPuzzle.parseKey(key) : null;
      if (date != null) yield DailyPuzzle.dateKey(date);
    }
  }

  /// The longest streak ever reached.
  int get bestStreak => _best;

  /// How many daily puzzles were finished in total.
  int get totalCompleted => _days.length;

  /// Streak freezes the player owns and has not used yet.
  int get freezes => _freezes;

  /// How many streak freezes have been used so far.
  int get freezesUsed => _frozen.length;

  /// The earliest finished day, or null if there is none yet.
  DateTime? get firstCompleted {
    if (_days.isEmpty) return null;
    // Keys are zero-padded, so the smallest text is the earliest date.
    return DailyPuzzle.parseKey(
      _days.reduce((a, b) => a.compareTo(b) < 0 ? a : b),
    );
  }

  DateTime? get _lastCompleted {
    if (_days.isEmpty) return null;
    return DailyPuzzle.parseKey(
      _days.reduce((a, b) => a.compareTo(b) > 0 ? a : b),
    );
  }

  /// The streak as of [today]: solved days in a row, ending today or
  /// yesterday. It drops to 0 once a day is missed and no freeze can cover
  /// it.
  int currentStreak(DateTime today) {
    final date = DailyPuzzle.dateOnly(today);
    if (isCompleted(date)) return _countEndingAt(date);
    final yesterday = _addDays(date, -1);
    if (isCompleted(yesterday)) return _countEndingAt(yesterday);
    if (freezeReady(date)) return _countEndingAt(_addDays(date, -2));
    return 0;
  }

  /// True when yesterday was missed but a streak freeze is standing by:
  /// solving [today]'s puzzle spends the freeze and keeps the streak.
  bool freezeReady(DateTime today) {
    final date = DailyPuzzle.dateOnly(today);
    return _freezes > 0 &&
        !isCompleted(date) &&
        !isCompleted(_addDays(date, -1)) &&
        isCompleted(_addDays(date, -2));
  }

  bool isCompleted(DateTime day) => _days.contains(DailyPuzzle.dateKey(day));

  /// True if [day] was missed and covered by a streak freeze.
  bool isFrozen(DateTime day) => _frozen.contains(DailyPuzzle.dateKey(day));

  /// The days of the month (1-31) that were finished in [month] of [year].
  Set<int> completedDaysIn(int year, int month) => _daysIn(_days, year, month);

  /// The days of the month (1-31) a streak freeze covered in [month].
  Set<int> frozenDaysIn(int year, int month) => _daysIn(_frozen, year, month);

  static Set<int> _daysIn(Set<String> keys, int year, int month) => {
    for (final key in keys)
      if (DailyPuzzle.parseKey(key) case final d?
          when d.year == year && d.month == month)
        d.day,
  };

  /// Call when the daily puzzle for [day] is solved. Solving the same day
  /// twice does not count twice. If exactly one day was missed before [day]
  /// and a freeze is available, the freeze is spent here.
  Future<StreakUpdate> recordCompletion(DateTime day) async {
    final date = DailyPuzzle.dateOnly(day);
    final before = currentStreak(date);
    if (isCompleted(date)) {
      return StreakUpdate(
        counted: false,
        streak: before,
        previousStreak: before,
      );
    }
    DateTime? frozenDay;
    // Freezes only patch the gap right before a new latest day. A day
    // filled in afterwards (the clock was set back) never spends one.
    final last = _lastCompleted;
    final isLatest = last == null || date.isAfter(last);
    if (isLatest && freezeReady(date)) {
      frozenDay = _addDays(date, -1);
      _frozen.add(DailyPuzzle.dateKey(frozenDay));
      _freezes--;
    }
    _days.add(DailyPuzzle.dateKey(date));
    final streak = _countEndingAt(date);
    final longest = _longestRun();
    if (longest > _best) _best = longest;
    await _persist();
    notifyListeners();
    return StreakUpdate(
      counted: true,
      streak: streak,
      previousStreak: before,
      freezeUsedOn: frozenDay,
    );
  }

  /// Gives the player [count] more streak freezes.
  Future<void> addFreezes(int count) async {
    if (count <= 0) return;
    _freezes += count;
    await _persist();
    notifyListeners();
  }

  /// Forgets every solved day and the best streak. Unused streak freezes
  /// were earned, so they are kept.
  Future<void> reset() async {
    _days.clear();
    _frozen.clear();
    _best = 0;
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    if (_days.isEmpty && _freezes == 0) {
      await _store.remove(_key);
      return;
    }
    final sorted = _days.toList()..sort();
    await _store.setJson(_key, {
      'days': sorted,
      'frozen': _frozen.toList()..sort(),
      'freezes': _freezes,
      'best': _best,
      if (sorted.isNotEmpty) ...{
        // Kept so an older version of the game can still read the streak.
        'last': sorted.last,
        'streak': _countEndingAt(DailyPuzzle.parseKey(sorted.last)!),
      },
    });
  }

  static DateTime _addDays(DateTime date, int days) =>
      DateTime.utc(date.year, date.month, date.day + days);

  /// Solved days in the unbroken chain that ends at [date]. Days covered by
  /// a freeze hold the chain together but are not counted.
  int _countEndingAt(DateTime date) {
    var count = 0;
    var day = DailyPuzzle.dateOnly(date);
    while (true) {
      if (isCompleted(day)) {
        count++;
      } else if (!isFrozen(day)) {
        return count;
      }
      day = _addDays(day, -1);
    }
  }

  /// The longest streak anywhere in the history.
  int _longestRun() {
    final dates = [for (final key in _days) DailyPuzzle.parseKey(key)!]..sort();
    var longest = 0;
    var run = 0;
    DateTime? previous;
    for (final date in dates) {
      final gap = previous == null
          ? 0
          : DailyPuzzle.daysBetween(previous, date);
      final continues = gap == 1 || (gap == 2 && isFrozen(_addDays(date, -1)));
      run = continues ? run + 1 : 1;
      if (run > longest) longest = run;
      previous = date;
    }
    return longest;
  }
}
