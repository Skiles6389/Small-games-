import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

const plan = StreakRewardPlan.standard;

DateTime day(int n) => DateTime(2026, 1, n, 12);

/// Solves the daily puzzle on days [from]..[to] of January 2026 (numbers
/// past 31 roll into the next months) and returns every reward given.
Future<List<GrantedReward>> solveDays(
  GameServices services,
  int from,
  int to,
) async {
  final granted = <GrantedReward>[];
  for (var n = from; n <= to; n++) {
    granted.addAll((await services.completeDaily(day(n))).rewards);
  }
  return granted;
}

List<String> titles(List<GrantedReward> granted) => [
  for (final g in granted) 'day ${g.day}: ${g.reward.title}',
];

void main() {
  group('StreakRewardPlan', () {
    test('the standard milestones', () {
      expect(
        [for (final m in plan.milestones) '${m.day}: ${m.title}'],
        [
          '3: Free hint',
          '7: Forest theme',
          '14: Streak freeze',
          '21: Dusk theme',
          '30: Ember theme + Steady flame badge',
        ],
      );
      expect(plan.lastFixedDay, 30);
      for (final d in [0, 1, 2, 4, 6, 8, 13, 29, 31, 36, 38]) {
        expect(plan.milestoneAt(d), isNull, reason: 'day $d');
      }
    });

    test('milestones are in order and name real themes', () {
      final days = [for (final m in plan.milestones) m.day];
      expect(days, [...days]..sort());
      expect(days.toSet().length, days.length);
      for (final m in plan.milestones) {
        for (final r in m.rewards) {
          if (r.kind == RewardKind.theme) {
            expect(CalmThemes.all.map((t) => t.id), contains(r.id));
          }
        }
      }
    });

    test('after day 30: a hint every 7 days, a freeze every 28', () {
      expect(plan.milestoneAt(37)!.rewards, [const StreakReward.hints()]);
      expect(plan.milestoneAt(44)!.title, 'Free hint');
      expect(plan.milestoneAt(51)!.title, 'Free hint');
      expect(plan.milestoneAt(58)!.title, 'Free hint + Streak freeze');
      expect(plan.milestoneAt(86)!.title, 'Free hint + Streak freeze');
      expect(plan.milestoneAt(37)!.repeats, isTrue);
      expect(plan.milestoneAt(30)!.repeats, isFalse);
      expect(plan.milestoneAt(730), isNotNull, reason: 'it never runs out');
    });

    test('next and previous milestone days', () {
      const next = {
        0: 3,
        2: 3,
        3: 7,
        6: 7,
        7: 14,
        20: 21,
        29: 30,
        30: 37,
        36: 37,
        37: 44,
        57: 58,
        58: 65,
      };
      next.forEach((streak, expected) {
        expect(plan.nextMilestoneDay(streak), expected, reason: '$streak');
      });
      const previous = {
        0: 0,
        2: 0,
        3: 3,
        6: 3,
        7: 7,
        29: 21,
        30: 30,
        36: 30,
        37: 37,
        43: 37,
        58: 58,
        60: 58,
      };
      previous.forEach((streak, expected) {
        expect(plan.previousMilestoneDay(streak), expected, reason: '$streak');
      });
    });

    test('knows which day unlocks a theme or badge', () {
      expect(plan.unlockDayForTheme('midnight'), isNull);
      expect(plan.unlockDayForTheme('forest'), 7);
      expect(plan.unlockDayForTheme('dusk'), 21);
      expect(plan.unlockDayForTheme('ember'), 30);
      expect(plan.badges.single.title, 'Steady flame badge');
      expect(plan.dayOf(plan.badges.single), 30);
    });

    test('a plan without repeating rewards comes to an end', () {
      const short = StreakRewardPlan(
        milestones: [
          StreakMilestone(2, [StreakReward.hints(2)]),
        ],
      );
      expect(short.nextMilestoneDay(0), 2);
      expect(short.nextMilestoneDay(2), isNull);
      expect(short.milestoneAt(9), isNull);
      expect(short.previousMilestoneDay(50), 2);
      expect(short.milestones.single.title, '2 free hints');
    });

    test('every reward explains itself', () {
      for (final r in const [
        StreakReward.hints(),
        StreakReward.freezes(),
        StreakReward.theme('forest'),
        StreakReward.badge('b', name: 'Test'),
      ]) {
        expect(r.title, isNotEmpty);
        expect(r.description, isNotEmpty);
        expect(r.icon, isA<IconData>());
      }
      expect(const StreakReward.freezes(2).title, '2 streak freezes');
      expect(const StreakReward.hints(), const StreakReward.hints(1));
      expect(const StreakReward.hints(), isNot(const StreakReward.hints(2)));
      expect(
        const StreakReward.theme('forest'),
        isNot(const StreakReward.theme('dusk')),
      );
    });
  });

  group('earning rewards', () {
    late MemoryStore store;
    late GameServices services;
    StreakRewards rewards() => services.rewards;

    setUp(() {
      store = MemoryStore();
      services = GameServices.inMemory(gameId: 'g', store: store);
    });

    test('nothing is owned at the start', () {
      expect(rewards().hints, 0);
      expect(rewards().freezes, 0);
      expect(rewards().unlockedThemeIds, isEmpty);
      expect(rewards().earnedBadges, isEmpty);
      expect(rewards().isThemeUnlocked('midnight'), isTrue);
      expect(rewards().isThemeUnlocked('forest'), isFalse);
      expect(services.theme.id, 'midnight');
    });

    test('a 30-day streak earns every milestone on its day', () async {
      expect(await solveDays(services, 1, 2), isEmpty);
      expect(titles(await solveDays(services, 3, 3)), ['day 3: Free hint']);
      expect(rewards().hints, 1);
      expect(rewards().isEarned(3), isTrue);
      expect(rewards().isEarned(7), isFalse);

      expect(await solveDays(services, 4, 6), isEmpty);
      expect(titles(await solveDays(services, 7, 7)), ['day 7: Forest theme']);
      expect(rewards().isThemeUnlocked('forest'), isTrue);
      expect(rewards().isThemeUnlocked('dusk'), isFalse);

      expect(titles(await solveDays(services, 8, 14)), [
        'day 14: Streak freeze',
      ]);
      expect(rewards().freezes, 1);
      expect(services.streak.freezes, 1);

      expect(titles(await solveDays(services, 15, 21)), ['day 21: Dusk theme']);
      expect(titles(await solveDays(services, 22, 30)), [
        'day 30: Ember theme',
        'day 30: Steady flame badge',
      ]);
      expect(rewards().unlockedThemeIds, {'forest', 'dusk', 'ember'});
      expect(rewards().earnedBadges.single.name, 'Steady flame');
      expect(rewards().hints, 1);
      expect(rewards().freezes, 1);
    });

    test('then a hint every 7 days and a freeze every 28', () async {
      await solveDays(services, 1, 30);
      expect(titles(await solveDays(services, 31, 58)), [
        'day 37: Free hint',
        'day 44: Free hint',
        'day 51: Free hint',
        'day 58: Free hint',
        'day 58: Streak freeze',
      ]);
      expect(rewards().hints, 5);
      expect(rewards().freezes, 2);
      expect(services.streak.currentStreak(day(58)), 58);
    });

    test('a reward is given exactly once', () async {
      await solveDays(services, 1, 3);
      expect(rewards().hints, 1);

      // Solving the same day again (or again and again) gives nothing.
      for (var k = 0; k < 3; k++) {
        final again = await services.completeDaily(
          day(3).add(Duration(hours: k)),
        );
        expect(again.rewards, isEmpty);
        expect(again.streak.counted, isFalse);
      }
      expect(rewards().hints, 1);

      // Nor does restarting the app and solving it once more.
      final restarted = GameServices.inMemory(gameId: 'g', store: store);
      expect(restarted.rewards.hints, 1);
      expect((await restarted.completeDaily(day(3))).rewards, isEmpty);
      expect(restarted.rewards.hints, 1);

      // Calling the reward check directly for that date is also harmless.
      expect(
        await restarted.rewards.onStreakAdvanced(date: day(3), from: 2, to: 3),
        isEmpty,
      );
      expect(restarted.rewards.hints, 1);
      expect(restarted.rewards.isEarned(3), isTrue);
    });

    test('setting the clock back cannot earn a reward again', () async {
      await solveDays(services, 1, 3);
      // An earlier date than the last rewarded one is never looked at.
      expect(
        await rewards().onStreakAdvanced(date: day(2), from: 2, to: 3),
        isEmpty,
      );
      expect(
        await rewards().onStreakAdvanced(
          date: DateTime(2025, 12, 31),
          from: 6,
          to: 7,
        ),
        isEmpty,
      );
      expect(rewards().hints, 1);
      expect(rewards().isThemeUnlocked('forest'), isFalse);
    });

    test('everything earned is kept when the streak ends', () async {
      await solveDays(services, 1, 14);
      await rewards().spendHint();
      expect(rewards().hints, 0);

      // Miss two days: the streak is over (the freeze can't cover both).
      expect(services.streak.currentStreak(day(17)), 0);
      expect(rewards().isThemeUnlocked('forest'), isTrue);
      expect(rewards().isEarned(3), isTrue);
      expect(rewards().isEarned(14), isTrue);
      expect(rewards().freezes, 1);

      // "Reset statistics" wipes the streak history, not the rewards.
      await services.streak.reset();
      expect(rewards().isThemeUnlocked('forest'), isTrue);
      expect(rewards().freezes, 1);
      expect(services.streak.bestStreak, 0);
    });

    test('reaching an earned milestone again gives a free hint', () async {
      await solveDays(services, 1, 7);
      expect(rewards().hints, 1);
      expect(rewards().rewardsAt(3), [const StreakReward.hints()]);
      expect(rewards().rewardsAt(7), [const StreakReward.hints()]);
      expect(rewards().rewardsAt(14), [const StreakReward.freezes()]);

      // A new streak after a gap: days 10-16.
      expect(titles(await solveDays(services, 10, 16)), [
        'day 3: Free hint',
        'day 7: Free hint',
      ]);
      expect(rewards().hints, 3);
      expect(rewards().unlockedThemeIds, {'forest'});

      // Day 14 was never reached before, so it still gives its real reward.
      expect(titles(await solveDays(services, 17, 23)), [
        'day 14: Streak freeze',
      ]);
    });

    test(
      'a streak saved by a freeze keeps climbing to the next reward',
      () async {
        await solveDays(services, 1, 14);
        expect(rewards().freezes, 1);
        // Miss day 15; day 16 spends the freeze and is streak day 15.
        final back = await services.completeDaily(day(16));
        expect(back.streak.freezeUsed, isTrue);
        expect(back.streak.streak, 15);
        expect(back.rewards, isEmpty);
        expect(rewards().freezes, 0);
        // Six more days reach streak day 21 (calendar day 22).
        expect(titles(await solveDays(services, 17, 22)), [
          'day 21: Dusk theme',
        ]);
      },
    );

    test(
      'free hints are spent one at a time and never go below zero',
      () async {
        await solveDays(services, 1, 3);
        var notified = 0;
        rewards().addListener(() => notified++);
        expect(await rewards().spendHint(), isTrue);
        expect(rewards().hints, 0);
        expect(await rewards().spendHint(), isFalse);
        expect(rewards().hints, 0);
        expect(notified, 1);
      },
    );

    test('everything owned survives a restart', () async {
      await solveDays(services, 1, 30);
      await rewards().spendHint();
      await services.settings.setThemeId('dusk');

      final restarted = GameServices.inMemory(gameId: 'g', store: store);
      expect(restarted.rewards.hints, 0);
      expect(restarted.rewards.freezes, 1);
      expect(restarted.rewards.unlockedThemeIds, {'forest', 'dusk', 'ember'});
      expect(restarted.rewards.earnedBadges, hasLength(1));
      for (final m in plan.milestones) {
        expect(restarted.rewards.isEarned(m.day), isTrue);
      }
      expect(restarted.theme.id, 'dusk');
      expect(restarted.streak.currentStreak(day(30)), 30);
    });

    test('each game has its own rewards', () async {
      await solveDays(services, 1, 7);
      final other = GameServices.inMemory(gameId: 'other', store: store);
      expect(other.rewards.hints, 0);
      expect(other.rewards.isThemeUnlocked('forest'), isFalse);
    });

    test('unreadable saved rewards fall back to nothing owned', () {
      final damaged = MemoryStore({
        'g.rewards':
            '{"hints":-4,"themes":"forest","badges":[1,"streak30"],'
            '"claimed":["3",7],"last":20}',
      });
      final loaded = GameServices.inMemory(gameId: 'g', store: damaged).rewards;
      expect(loaded.hints, 0);
      expect(loaded.unlockedThemeIds, isEmpty);
      expect(loaded.earnedBadges, hasLength(1));
      expect(loaded.isEarned(3), isFalse);
      expect(loaded.isEarned(7), isTrue);
    });
  });

  group('players who had a streak before rewards existed', () {
    test('get the milestones they already passed, once', () async {
      // Saved by the previous version: an 8-day best streak, no rewards.
      final store = MemoryStore({
        'g.streak':
            '{"days":["2026-01-01","2026-01-02","2026-01-03","2026-01-04",'
            '"2026-01-05","2026-01-06","2026-01-07","2026-01-08"],"best":8}',
      });
      final services = GameServices.inMemory(gameId: 'g', store: store);
      expect(services.rewards.hints, 0);

      expect(titles(await services.rewards.catchUp()), [
        'day 3: Free hint',
        'day 7: Forest theme',
      ]);
      expect(services.rewards.hints, 1);
      expect(services.rewards.isThemeUnlocked('forest'), isTrue);
      expect(services.rewards.isEarned(14), isFalse);

      // Every later start finds nothing more to hand out.
      expect(await services.rewards.catchUp(), isEmpty);
      final restarted = GameServices.inMemory(gameId: 'g', store: store);
      expect(await restarted.rewards.catchUp(), isEmpty);
      expect(restarted.rewards.hints, 1);

      // The streak simply carries on.
      final next = await restarted.completeDaily(day(9));
      expect(next.streak.streak, 9);
      expect(next.rewards, isEmpty);
    });

    test('initialize does the catching up', () async {
      final store = MemoryStore({
        'g.streak': '{"last":"2026-01-04","streak":4,"best":4}',
      });
      final services = GameServices.inMemory(gameId: 'g', store: store);
      await services.initialize();
      expect(services.rewards.hints, 1);
      expect(services.rewards.isEarned(3), isTrue);
    });

    test('a new player gets nothing for free', () async {
      final services = GameServices.inMemory(gameId: 'g');
      expect(await services.rewards.catchUp(), isEmpty);
      expect(services.rewards.hints, 0);
    });
  });

  group('hints and themes through GameServices', () {
    testWidgets('a free hint is used instead of showing an ad', (tester) async {
      final services = GameServices.inMemory(gameId: 'g');
      final ads = services.ads as FakeAdService;
      await solveDays(services, 1, 3);
      late BuildContext context;
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      );

      expect((await services.earnHint(context)).earned, isTrue);
      expect(ads.rewardedShown, isEmpty, reason: 'no ad for a free hint');
      expect(services.rewards.hints, 0);

      // Out of free hints: now the (fake) video is what earns the hint.
      expect((await services.earnHint(context)).earned, isTrue);
      expect(ads.rewardedShown, ['hint']);
      expect(services.rewards.hints, 0);

      // A video closed early, or none available, earns nothing.
      ads.nextRewardedResult = RewardedAdResult.dismissed;
      expect(await services.earnHint(context), RewardedAdResult.dismissed);
      ads.nextRewardedResult = RewardedAdResult.unavailable;
      expect(await services.earnHint(context), RewardedAdResult.unavailable);
      expect(ads.rewardedShown, ['hint', 'hint', 'hint']);
    });

    testWidgets('players without ads keep their free hints', (tester) async {
      final services = GameServices.inMemory(gameId: 'g');
      await solveDays(services, 1, 3);
      await services.purchases.buyRemoveAds();
      late BuildContext context;
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      );
      expect((await services.earnHint(context)).earned, isTrue);
      expect(services.rewards.hints, 1, reason: 'hints are free anyway');
      expect((services.ads as FakeAdService).rewardedShown, isEmpty);
    });

    test('a locked theme cannot be in use', () async {
      final services = GameServices.inMemory(gameId: 'g');
      await services.settings.setThemeId('ember');
      expect(services.theme.id, 'midnight', reason: 'ember is still locked');
      await services.settings.setThemeId('no-such-theme');
      expect(services.theme.id, 'midnight');

      await solveDays(services, 1, 7);
      await services.settings.setThemeId('forest');
      expect(services.theme, CalmThemes.forest);
      expect(services.theme.colors, CalmColors.forest);
    });
  });
}
