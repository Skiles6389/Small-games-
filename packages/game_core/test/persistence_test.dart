import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('the phone\'s own storage', () {
    test('a saved value that is not text is treated as missing, and the '
        'game still opens', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      // What an older build, a backup or a tool might have left behind.
      SharedPreferences.setMockInitialValues({
        'purchases.removeAds': true,
        'settings': 7,
        'note': 'text',
      });
      final store = await SharedPreferencesStore.create();
      expect(store.getString('purchases.removeAds'), isNull);
      expect(store.getString('settings'), isNull);
      expect(store.getJson('settings'), isNull);
      expect(store.getString('note'), 'text');
      expect(store.getString('nothing'), isNull);

      // Everything a game reads at startup copes.
      final services = GameServices(
        gameId: 'g',
        store: store,
        ads: FakeAdService(rewardedDuration: Duration.zero),
        purchases: FakePurchaseService(store),
      );
      await services.initialize();
      expect(services.purchases.adsRemoved, isFalse);
      expect(services.settings.tutorialSeen, isFalse);

      // And writing over it works.
      await store.setString('settings', '{}');
      expect(store.getString('settings'), '{}');
    });
  });

  group('StreakTracker', () {
    test('counts consecutive days and resets after a gap', () async {
      final store = MemoryStore();
      final streak = StreakTracker(store, gameId: 'g');
      final day1 = DateTime(2026, 5, 1, 9);

      expect(streak.currentStreak(day1), 0);
      await streak.recordCompletion(day1);
      await streak.recordCompletion(day1.add(const Duration(hours: 5)));
      expect(streak.currentStreak(day1), 1, reason: 'same day counts once');

      final day2 = DateTime(2026, 5, 2, 20);
      await streak.recordCompletion(day2);
      expect(streak.currentStreak(day2), 2);
      expect(
        streak.currentStreak(DateTime(2026, 5, 3)),
        2,
        reason: 'still alive the next day',
      );
      expect(
        streak.currentStreak(DateTime(2026, 5, 4)),
        0,
        reason: 'a missed day breaks it',
      );

      await streak.recordCompletion(DateTime(2026, 5, 5));
      expect(streak.currentStreak(DateTime(2026, 5, 5)), 1);
      expect(streak.bestStreak, 2);
      expect(streak.isCompleted(DateTime(2026, 5, 5, 23)), isTrue);

      final reloaded = StreakTracker(store, gameId: 'g');
      expect(reloaded.currentStreak(DateTime(2026, 5, 5)), 1);
      expect(reloaded.bestStreak, 2);
    });

    test('remembers every finished day for the calendar', () async {
      final store = MemoryStore();
      final streak = StreakTracker(store, gameId: 'g');
      expect(streak.firstCompleted, isNull);
      expect(streak.totalCompleted, 0);

      for (final day in [28, 29, 30]) {
        await streak.recordCompletion(DateTime(2026, 4, day, 21));
      }
      await streak.recordCompletion(DateTime(2026, 5, 1, 8));
      await streak.recordCompletion(DateTime(2026, 5, 3, 8));

      expect(streak.completedDaysIn(2026, 4), {28, 29, 30});
      expect(streak.completedDaysIn(2026, 5), {1, 3});
      expect(streak.completedDaysIn(2026, 6), isEmpty);
      expect(streak.totalCompleted, 5);
      expect(streak.firstCompleted, DateTime.utc(2026, 4, 28));
      expect(streak.bestStreak, 4, reason: 'Apr 28 - May 1 crosses a month');
      expect(streak.currentStreak(DateTime(2026, 5, 3)), 1);
      expect(streak.isCompleted(DateTime(2026, 5, 2)), isFalse);

      final reloaded = StreakTracker(store, gameId: 'g');
      expect(reloaded.completedDaysIn(2026, 4), {28, 29, 30});
      expect(reloaded.totalCompleted, 5);
      expect(reloaded.bestStreak, 4);

      await reloaded.reset();
      expect(reloaded.totalCompleted, 0);
      expect(reloaded.bestStreak, 0);
      expect(StreakTracker(store, gameId: 'g').totalCompleted, 0);
    });

    test('streaks saved before the calendar existed are kept', () {
      // The old format: only the last day, the streak length and the best.
      final store = MemoryStore({
        'g.streak': '{"last":"2026-05-02","streak":3,"best":8}',
      });
      final streak = StreakTracker(store, gameId: 'g');
      expect(streak.currentStreak(DateTime(2026, 5, 2)), 3);
      expect(streak.currentStreak(DateTime(2026, 5, 3)), 3);
      expect(streak.currentStreak(DateTime(2026, 5, 4)), 0);
      expect(streak.bestStreak, 8);
      expect(streak.completedDaysIn(2026, 4), {30});
      expect(streak.completedDaysIn(2026, 5), {1, 2});
    });

    test('damaged history is ignored instead of crashing', () {
      final store = MemoryStore({
        'g.streak': '{"days":["2026-05-02","oops",7,"2026-5-3"],"best":1}',
      });
      final streak = StreakTracker(store, gameId: 'g');
      expect(streak.completedDaysIn(2026, 5), {2, 3});
      expect(streak.bestStreak, 2);
    });
  });

  group('StatsRepository', () {
    test('tracks played, won and best times per mode', () async {
      final store = MemoryStore();
      final stats = StatsRepository(store, gameId: 'g');
      await stats.recordStart('easy');
      await stats.recordStart('easy');
      expect(await stats.recordWin('easy', 300), isTrue);
      await stats.recordStart('easy');
      expect(await stats.recordWin('easy', 400), isFalse);
      expect(await stats.recordWin('easy', 200), isTrue);

      final easy = stats.statsFor('easy');
      expect(easy.played, 3);
      expect(easy.won, 3);
      expect(easy.bestSeconds, 200);
      expect(easy.averageSeconds, 300);
      expect(stats.statsFor('hard').played, 0);

      final reloaded = StatsRepository(store, gameId: 'g');
      expect(reloaded.statsFor('easy').bestSeconds, 200);
      expect(reloaded.overall.played, 3);

      await reloaded.reset();
      expect(reloaded.overall.played, 0);
    });
  });

  group('SettingsController', () {
    test('persists flags with defaults', () async {
      final store = MemoryStore();
      final settings = SettingsController(store);
      expect(settings.hapticsEnabled, isTrue);
      expect(settings.getBool('custom', defaultValue: false), isFalse);
      await settings.setHapticsEnabled(false);
      await settings.setBool('custom', true);

      final reloaded = SettingsController(store);
      expect(reloaded.hapticsEnabled, isFalse);
      expect(reloaded.getBool('custom', defaultValue: false), isTrue);
    });

    test('shared defaults: vibration on, sound off, normal text, '
        '3-mistake limit', () {
      final settings = SettingsController(MemoryStore());
      expect(settings.hapticsEnabled, isTrue);
      expect(settings.soundEnabled, isFalse);
      expect(settings.largerText, isFalse);
      // A player who never opens Settings still plays with the limit.
      expect(settings.mistakeLimit, 3);
      expect(SettingsController.defaultMistakeLimit, 3);
      expect(settings.tutorialSeen, isFalse);
    });

    test('persists choices (numbers) next to switches', () async {
      final store = MemoryStore();
      final settings = SettingsController(store);
      var notified = 0;
      settings.addListener(() => notified++);

      await settings.setMistakeLimit(3);
      await settings.setMistakeLimit(3);
      await settings.setSoundEnabled(true);
      await settings.setLargerText(true);
      await settings.setTutorialSeen(true);
      expect(notified, 4, reason: 'setting the same value again is a no-op');

      final reloaded = SettingsController(store);
      expect(reloaded.mistakeLimit, 3);
      expect(reloaded.soundEnabled, isTrue);
      expect(reloaded.largerText, isTrue);
      expect(reloaded.tutorialSeen, isTrue);
      expect(reloaded.getInt('missing', defaultValue: 7), 7);
      // A switch read as a number (or the reverse) falls back to the default.
      expect(reloaded.getInt(SettingsController.soundKey, defaultValue: 5), 5);
      expect(
        reloaded.getBool(
          SettingsController.mistakeLimitKey,
          defaultValue: false,
        ),
        isFalse,
      );
    });

    test('unreadable saved values are ignored', () {
      final store = MemoryStore({
        'settings': '{"haptics":"yes","sound":true,"mistakeLimit":3.5}',
      });
      final settings = SettingsController(store);
      expect(settings.hapticsEnabled, isTrue);
      expect(settings.soundEnabled, isTrue);
      expect(settings.mistakeLimit, SettingsController.defaultMistakeLimit);
    });

    test('a player who switched the mistake limit off keeps it off', () async {
      final store = MemoryStore();
      await SettingsController(store).setMistakeLimit(0);
      expect(SettingsController(store).mistakeLimit, 0);
    });
  });

  group('SaveSlot', () {
    test('saves, loads and clears', () async {
      final store = MemoryStore();
      final slot = SaveSlot(store, gameId: 'g', name: 'current');
      expect(slot.hasSave, isFalse);
      await slot.save({
        'a': 1,
        'b': [1, 2],
      });
      expect(slot.load(), {
        'a': 1,
        'b': [1, 2],
      });
      await slot.clear();
      expect(slot.load(), isNull);
    });

    test('corrupt data loads as null instead of crashing', () {
      final store = MemoryStore({'g.save.current': '{not json'});
      expect(SaveSlot(store, gameId: 'g', name: 'current').load(), isNull);
    });
  });

  group('FakePurchaseService', () {
    test('remove ads is remembered', () async {
      final store = MemoryStore();
      final p = FakePurchaseService(store);
      await p.initialize();
      expect(p.adsRemoved, isFalse);
      expect(await p.buyRemoveAds(), PurchaseResult.purchased);
      expect(p.adsRemoved, isTrue);

      final again = FakePurchaseService(store);
      await again.initialize();
      expect(again.adsRemoved, isTrue);
    });
  });
}
