import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// Solves [count] days in a row starting on [first] (at the given hour).
Future<void> solveRun(
  StreakTracker streak,
  DateTime first,
  int count, {
  int hour = 12,
}) async {
  for (var k = 0; k < count; k++) {
    await streak.recordCompletion(
      DateTime(first.year, first.month, first.day + k, hour),
    );
  }
}

void main() {
  late MemoryStore store;
  late StreakTracker streak;

  setUp(() {
    store = MemoryStore();
    streak = StreakTracker(store, gameId: 'g');
  });

  group('counting days', () {
    test('each solve reports how the streak changed', () async {
      final first = await streak.recordCompletion(DateTime(2026, 5, 1, 9));
      expect(first.counted, isTrue);
      expect(first.previousStreak, 0);
      expect(first.streak, 1);
      expect(first.increased, isTrue);
      expect(first.freezeUsed, isFalse);

      final second = await streak.recordCompletion(DateTime(2026, 5, 2, 9));
      expect(second.previousStreak, 1);
      expect(second.streak, 2);
    });

    test('solving the same day again changes nothing', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 3);
      var notified = 0;
      streak.addListener(() => notified++);

      for (final hour in [0, 7, 12, 23]) {
        final again = await streak.recordCompletion(
          DateTime(2026, 5, 3, hour, 59),
        );
        expect(again.counted, isFalse);
        expect(again.increased, isFalse);
        expect(again.streak, 3);
        expect(again.previousStreak, 3);
      }
      expect(streak.currentStreak(DateTime(2026, 5, 3)), 3);
      expect(streak.totalCompleted, 3);
      expect(notified, 0);
    });

    test('the streak waits a day for today\'s puzzle, then ends', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 4);
      expect(streak.currentStreak(DateTime(2026, 5, 4, 23, 59)), 4);
      expect(
        streak.currentStreak(DateTime(2026, 5, 5, 0, 0)),
        4,
        reason: 'the next day has only just begun',
      );
      expect(streak.currentStreak(DateTime(2026, 5, 5, 23, 59)), 4);
      expect(
        streak.currentStreak(DateTime(2026, 5, 6, 0, 0)),
        0,
        reason: 'May 5 was missed',
      );
    });

    test('a missed day starts the streak again at 1', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 4);
      final back = await streak.recordCompletion(DateTime(2026, 5, 6));
      expect(back.previousStreak, 0);
      expect(back.streak, 1);
      expect(back.freezeUsed, isFalse);
      expect(streak.bestStreak, 4);
      expect(streak.totalCompleted, 5, reason: 'solved days are not lost');
    });
  });

  group('dates and times', () {
    test('calendar days count, not hours', () async {
      // One minute before midnight and one minute after: two days.
      await streak.recordCompletion(DateTime(2026, 5, 1, 23, 59));
      final next = await streak.recordCompletion(DateTime(2026, 5, 2, 0, 1));
      expect(next.streak, 2);

      // Nearly 48 hours apart, but still neighbouring dates.
      final late = await streak.recordCompletion(DateTime(2026, 5, 3, 23, 58));
      expect(late.streak, 3);

      // Barely over 24 hours later, yet a whole date (May 4) was skipped.
      final skipped = await streak.recordCompletion(DateTime(2026, 5, 5, 0, 1));
      expect(skipped.streak, 1);
    });

    test('exact midnight belongs to the new day', () async {
      await streak.recordCompletion(DateTime(2026, 5, 1, 23, 59, 59, 999));
      expect(streak.isCompleted(DateTime(2026, 5, 2)), isFalse);
      await streak.recordCompletion(DateTime(2026, 5, 2));
      expect(streak.currentStreak(DateTime(2026, 5, 2)), 2);
    });

    test(
      'month ends, year ends and leap days are ordinary neighbours',
      () async {
        await solveRun(streak, DateTime(2026, 12, 30), 4);
        expect(streak.currentStreak(DateTime(2027, 1, 2)), 4);

        // 2028 is a leap year: Feb 28, Feb 29, Mar 1.
        final leap = StreakTracker(MemoryStore(), gameId: 'g');
        await solveRun(leap, DateTime(2028, 2, 27), 4);
        expect(leap.currentStreak(DateTime(2028, 3, 1)), 4);
        expect(leap.completedDaysIn(2028, 2), {27, 28, 29});

        // 2027 is not: Feb 28 is followed by Mar 1.
        final plain = StreakTracker(MemoryStore(), gameId: 'g');
        await solveRun(plain, DateTime(2027, 2, 27), 3);
        expect(plain.currentStreak(DateTime(2027, 3, 1)), 3);
      },
    );

    test(
      'clock changes for summer time do not break or pad a streak',
      () async {
        // Days when clocks jump in Europe and the US (23- and 25-hour days),
        // played late one night and early the next.
        for (final change in [
          DateTime(2026, 3, 8),
          DateTime(2026, 3, 29),
          DateTime(2026, 10, 25),
          DateTime(2026, 11, 1),
        ]) {
          final s = StreakTracker(MemoryStore(), gameId: 'g');
          for (var k = -3; k <= 3; k++) {
            await s.recordCompletion(
              DateTime(
                change.year,
                change.month,
                change.day + k,
                k.isEven ? 23 : 0,
                30,
              ),
            );
          }
          final end = DateTime(change.year, change.month, change.day + 3);
          expect(s.currentStreak(end), 7, reason: 'around $change');
          expect(s.bestStreak, 7);
        }
      },
    );

    test('the date of the moment it is given is what counts', () async {
      // The game passes the phone's local time. Whatever time zone that is,
      // the tracker only reads the calendar date off it.
      final local = DateTime(2026, 5, 1, 23, 30);
      final utc = DateTime.utc(2026, 5, 2, 0, 30);
      await streak.recordCompletion(local);
      expect(streak.isCompleted(DateTime(2026, 5, 1)), isTrue);
      expect(streak.isCompleted(DateTime.utc(2026, 5, 1, 4)), isTrue);
      await streak.recordCompletion(utc);
      expect(streak.completedDaysIn(2026, 5), {1, 2});
      expect(streak.currentStreak(utc), 2);
    });

    test('travelling back a day does not count a day twice', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 3);
      // The phone's date goes back to May 2 (a flight west, or the clock
      // was changed). That day is already solved.
      final again = await streak.recordCompletion(DateTime(2026, 5, 2, 22));
      expect(again.counted, isFalse);
      expect(streak.currentStreak(DateTime(2026, 5, 2)), 2);
      expect(streak.currentStreak(DateTime(2026, 5, 3)), 3);
      expect(streak.totalCompleted, 3);
    });

    test('filling in an earlier day later joins the runs', () async {
      await streak.recordCompletion(DateTime(2026, 5, 1));
      await streak.recordCompletion(DateTime(2026, 5, 3));
      expect(streak.currentStreak(DateTime(2026, 5, 3)), 1);
      final filled = await streak.recordCompletion(DateTime(2026, 5, 2));
      expect(filled.streak, 2, reason: 'as of May 2');
      expect(streak.currentStreak(DateTime(2026, 5, 3)), 3);
      expect(streak.bestStreak, 3);
    });
  });

  group('streak freeze', () {
    test('covers one missed day when the next puzzle is solved', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 5);
      await streak.addFreezes(1);

      // May 6 is missed. On May 7 the streak is still alive, on hold.
      final may7 = DateTime(2026, 5, 7, 8);
      expect(streak.freezeReady(may7), isTrue);
      expect(streak.currentStreak(may7), 5);
      expect(streak.freezes, 1, reason: 'looking does not spend it');
      expect(streak.isFrozen(DateTime(2026, 5, 6)), isFalse);

      final update = await streak.recordCompletion(may7);
      expect(update.freezeUsed, isTrue);
      expect(update.freezeUsedOn, DateTime.utc(2026, 5, 6));
      expect(update.previousStreak, 5);
      expect(update.streak, 6, reason: 'the covered day is not counted');
      expect(streak.freezes, 0);
      expect(streak.freezesUsed, 1);
      expect(streak.isFrozen(DateTime(2026, 5, 6)), isTrue);
      expect(streak.isCompleted(DateTime(2026, 5, 6)), isFalse);
      expect(streak.frozenDaysIn(2026, 5), {6});
      expect(streak.totalCompleted, 6);
      expect(streak.bestStreak, 6);
      expect(streak.freezeReady(may7), isFalse);

      await streak.recordCompletion(DateTime(2026, 5, 8));
      expect(streak.currentStreak(DateTime(2026, 5, 8)), 7);
    });

    test('is kept when two days in a row are missed', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 5);
      await streak.addFreezes(2);

      // May 6 and May 7 are both missed.
      final may8 = DateTime(2026, 5, 8);
      expect(streak.freezeReady(may8), isFalse);
      expect(streak.currentStreak(may8), 0);
      final update = await streak.recordCompletion(may8);
      expect(update.freezeUsed, isFalse);
      expect(update.streak, 1);
      expect(streak.freezes, 2, reason: 'not wasted on a lost streak');
      expect(streak.frozenDaysIn(2026, 5), isEmpty);
    });

    test('without one, a single missed day ends the streak', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 5);
      expect(streak.freezeReady(DateTime(2026, 5, 7)), isFalse);
      expect(streak.currentStreak(DateTime(2026, 5, 7)), 0);
      final update = await streak.recordCompletion(DateTime(2026, 5, 7));
      expect(update.streak, 1);
    });

    test('each missed day needs its own freeze', () async {
      await streak.addFreezes(1);
      await solveRun(streak, DateTime(2026, 5, 1), 3);
      // Miss May 4 (covered), solve May 5, miss May 6 (nothing left).
      expect((await streak.recordCompletion(DateTime(2026, 5, 5))).streak, 4);
      expect(streak.freezes, 0);
      expect((await streak.recordCompletion(DateTime(2026, 5, 7))).streak, 1);

      final two = StreakTracker(MemoryStore(), gameId: 'g');
      await two.addFreezes(2);
      await solveRun(two, DateTime(2026, 5, 1), 3);
      await two.recordCompletion(DateTime(2026, 5, 5));
      final update = await two.recordCompletion(DateTime(2026, 5, 7));
      expect(update.streak, 5);
      expect(two.frozenDaysIn(2026, 5), {4, 6});
      expect(two.bestStreak, 5);
      expect(two.freezes, 0);
    });

    test('is not spent when there is no streak to save', () async {
      await streak.addFreezes(1);
      expect(streak.freezeReady(DateTime(2026, 5, 1)), isFalse);
      await streak.recordCompletion(DateTime(2026, 5, 1));
      expect(streak.freezes, 1);

      // Solved today already: nothing to protect.
      expect(streak.freezeReady(DateTime(2026, 5, 1, 20)), isFalse);
      // Yesterday solved: nothing was missed.
      expect(streak.freezeReady(DateTime(2026, 5, 2)), isFalse);
    });

    test('is not spent by solving the same day twice', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 2);
      await streak.addFreezes(2);
      await streak.recordCompletion(DateTime(2026, 5, 4, 9));
      final again = await streak.recordCompletion(DateTime(2026, 5, 4, 21));
      expect(again.freezeUsed, isFalse);
      expect(streak.freezes, 1);
      expect(streak.frozenDaysIn(2026, 5), {3});
    });

    test('is not spent on a day filled in after the fact', () async {
      await streak.recordCompletion(DateTime(2026, 5, 1));
      await streak.recordCompletion(DateTime(2026, 5, 5));
      await streak.addFreezes(1);
      // The clock is set back to May 3: May 2 was "missed" and May 1 solved.
      final update = await streak.recordCompletion(DateTime(2026, 5, 3));
      expect(update.freezeUsed, isFalse);
      expect(streak.freezes, 1);
    });

    test('adding none or a negative number does nothing', () async {
      await streak.addFreezes(0);
      await streak.addFreezes(-3);
      expect(streak.freezes, 0);
      expect(store.getString('g.streak'), isNull);
    });
  });

  group('saving', () {
    test('freezes and covered days survive a restart', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 3);
      await streak.addFreezes(2);
      await streak.recordCompletion(DateTime(2026, 5, 5));

      final reloaded = StreakTracker(store, gameId: 'g');
      expect(reloaded.currentStreak(DateTime(2026, 5, 5)), 4);
      expect(reloaded.freezes, 1);
      expect(reloaded.frozenDaysIn(2026, 5), {4});
      expect(reloaded.completedDaysIn(2026, 5), {1, 2, 3, 5});
      expect(reloaded.bestStreak, 4);

      // And the streak carries on from there.
      final next = await reloaded.recordCompletion(DateTime(2026, 5, 6));
      expect(next.streak, 5);
    });

    test('each game keeps its own streak', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 3);
      final other = StreakTracker(store, gameId: 'other');
      expect(other.currentStreak(DateTime(2026, 5, 3)), 0);
      expect(other.totalCompleted, 0);
    });

    test('reset clears the days but keeps unused freezes', () async {
      await solveRun(streak, DateTime(2026, 5, 1), 3);
      await streak.addFreezes(2);
      await streak.recordCompletion(DateTime(2026, 5, 5));
      await streak.reset();

      expect(streak.currentStreak(DateTime(2026, 5, 5)), 0);
      expect(streak.bestStreak, 0);
      expect(streak.totalCompleted, 0);
      expect(streak.freezesUsed, 0);
      expect(streak.freezes, 1);
      final reloaded = StreakTracker(store, gameId: 'g');
      expect(reloaded.freezes, 1);
      expect(reloaded.totalCompleted, 0);
    });

    test('data from the previous version (no freezes) still loads', () {
      final old = MemoryStore({
        'g.streak':
            '{"days":["2026-05-01","2026-05-02","2026-05-03"],"best":5,'
            '"last":"2026-05-03","streak":3}',
      });
      final loaded = StreakTracker(old, gameId: 'g');
      expect(loaded.currentStreak(DateTime(2026, 5, 3)), 3);
      expect(loaded.bestStreak, 5);
      expect(loaded.freezes, 0);
      expect(loaded.freezesUsed, 0);
    });

    test('damaged freeze data is ignored instead of crashing', () {
      final damaged = MemoryStore({
        'g.streak':
            '{"days":["2026-05-01","2026-05-03","2026-05-09"],'
            '"frozen":["2026-05-02","2026-05-06","nope",7,"2026-05-03"],'
            '"freezes":"many","best":"x"}',
      });
      final loaded = StreakTracker(damaged, gameId: 'g');
      expect(loaded.frozenDaysIn(2026, 5), {
        2,
      }, reason: 'only a day between two solved days can be covered');
      expect(loaded.freezes, 0);
      expect(loaded.currentStreak(DateTime(2026, 5, 3)), 2);
      expect(loaded.bestStreak, 2);
    });
  });
}
