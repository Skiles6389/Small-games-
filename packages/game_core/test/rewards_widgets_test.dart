import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget app(Widget home, GameServices services) => GameServicesScope(
  services: services,
  child: MaterialApp(theme: CalmTheme.build(), home: home),
);

DateTime day(int n) => DateTime(2026, 1, n, 12);

Future<void> solveDays(GameServices services, int from, int to) async {
  for (var n = from; n <= to; n++) {
    await services.completeDaily(day(n));
  }
}

/// The number the streak counter is showing right now.
String shownCount(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('streak-count'))).data!;

void main() {
  group('StreakCounter', () {
    testWidgets('invites a new player to start', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await tester.pumpWidget(
        app(Scaffold(body: StreakCounter(today: day(1))), services),
      );
      expect(shownCount(tester), '0');
      expect(find.text('day streak'), findsOneWidget);
      expect(
        find.text('Solve the daily puzzle to start a streak'),
        findsOneWidget,
      );
      final flame = tester.widget<StreakFlame>(find.byType(StreakFlame));
      expect(flame.lit, isFalse);
      expect(flame.pulse, 0, reason: 'no animation on first sight');
    });

    testWidgets('shows the streak and the next reward, and can be tapped', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 5);
      var taps = 0;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: StreakCounter(today: day(5), onTap: () => taps++),
          ),
          services,
        ),
      );
      expect(shownCount(tester), '5');
      expect(find.text('2 days to go · Forest theme'), findsOneWidget);
      expect(tester.widget<StreakFlame>(find.byType(StreakFlame)).lit, isTrue);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, closeTo(0.5, 0.001), reason: 'day 5 between 3 and 7');
      expect(
        find.bySemanticsLabel(RegExp(r'^5 day streak\. 2 days to go')),
        findsOneWidget,
      );

      await tester.tap(find.byType(StreakCounter));
      expect(taps, 1);
    });

    testWidgets('counts up with a short animation when the streak grows', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 6);
      await tester.pumpWidget(
        app(Scaffold(body: StreakCounter(today: day(7))), services),
      );
      await tester.pumpAndSettle();
      expect(shownCount(tester), '6');
      expect(
        tester.widget<StreakFlame>(find.byType(StreakFlame)).pulse,
        0,
        reason: 'no animation on first sight',
      );

      await services.completeDaily(day(7));
      await tester.pump();
      expect(shownCount(tester), '6', reason: 'the old number leaves first');
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue, reason: 'animating');

      // Half way: the new number is arriving and the flame is swollen.
      await tester.pump(const Duration(milliseconds: 800));
      expect(shownCount(tester), '7');
      final flame = tester.widget<StreakFlame>(find.byType(StreakFlame));
      expect(flame.pulse, greaterThan(0.3));
      expect(flame.ring, inExclusiveRange(0, 1));

      // It is short, and ends at rest on the new number.
      final frames = await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
      );
      expect(frames, lessThan(12), reason: 'done within about a second');
      expect(shownCount(tester), '7');
      final rested = tester.widget<StreakFlame>(find.byType(StreakFlame));
      expect(rested.pulse, closeTo(0, 0.001));
      expect(find.text('7 days to go · Streak freeze'), findsOneWidget);
    });

    testWidgets('waits to celebrate until its screen is showing again', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 2);
      await tester.pumpWidget(
        app(Scaffold(body: StreakCounter(today: day(3))), services),
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));

      // Another screen (the game) covers the counter while the daily puzzle
      // is won.
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Game')),
        ),
      );
      await tester.pumpAndSettle();
      await services.completeDaily(day(3));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('streak-count'), skipOffstage: false),
            )
            .data,
        '2',
        reason: 'still the old number, saved for when the player looks',
      );

      // Back on the counter's screen: now it counts up.
      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
      expect(shownCount(tester), '3');
    });

    testWidgets('jumps straight to the new number with reduce motion', (
      tester,
    ) async {
      usePhoneScreen(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final services = GameServices.inMemory();
      await solveDays(services, 1, 2);
      await tester.pumpWidget(
        app(Scaffold(body: StreakCounter(today: day(3))), services),
      );
      await services.completeDaily(day(3));
      await tester.pump();
      expect(shownCount(tester), '3');
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('drops without fuss when the streak is lost', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 4);
      await tester.pumpWidget(
        app(Scaffold(body: StreakCounter(today: day(4))), services),
      );
      expect(shownCount(tester), '4');
      await services.streak.reset();
      await tester.pump();
      expect(shownCount(tester), '0');
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('says when a streak freeze is standing by', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 14);
      // Day 15 was missed; it is now day 16.
      await tester.pumpWidget(
        app(Scaffold(body: StreakCounter(today: day(16))), services),
      );
      expect(shownCount(tester), '14');
      expect(
        find.text('Freeze ready · solve today to keep your streak'),
        findsOneWidget,
      );

      // A day later it would be too late.
      await tester.pumpWidget(
        app(Scaffold(body: StreakCounter(today: day(17))), services),
      );
      expect(shownCount(tester), '0');
    });

    testWidgets('wears the badge once it is earned', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 29);
      await tester.pumpWidget(
        app(Scaffold(body: StreakCounter(today: day(30))), services),
      );
      expect(find.byIcon(Icons.workspace_premium_rounded), findsNothing);
      await services.completeDaily(day(30));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.workspace_premium_rounded), findsOneWidget);
      expect(find.text('7 days to go · Free hint'), findsOneWidget);
    });
  });

  group('StreakRewardsScreen', () {
    Finder milestone(int day) => find.byKey(ValueKey('milestone-$day'));
    bool hasText(Finder row, String text) => find
        .descendant(of: row, matching: find.text(text))
        .evaluate()
        .isNotEmpty;

    testWidgets('a new player sees every milestone still ahead', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await tester.pumpWidget(
        app(StreakRewardsScreen(today: day(1)), services),
      );
      expect(find.text('Streak rewards'), findsOneWidget);
      expect(find.text('Next: Free hint'), findsOneWidget);
      expect(find.text('3 days to go'), findsOneWidget);
      expect(
        find.text("Solve today's puzzle to start a streak."),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('0 Free hints'), findsOneWidget);
      expect(find.bySemanticsLabel('0 Streak freezes'), findsOneWidget);
      expect(hasText(milestone(3), 'Day 3 · 3 days to go'), isTrue);
      expect(hasText(milestone(7), 'Forest theme'), isTrue);
      expect(hasText(milestone(7), 'Day 7'), isTrue);
      expect(hasText(milestone(14), 'Streak freeze'), isTrue);
      expect(hasText(milestone(21), 'Dusk theme'), isTrue);
      await tester.scrollUntilVisible(find.text('HOW STREAKS WORK'), 200);
      expect(
        hasText(milestone(30), 'Ember theme + Steady flame badge'),
        isTrue,
      );
      expect(find.text('Every 7 days after day 30'), findsOneWidget);
      expect(find.text('Every 28 days after day 30'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
    });

    testWidgets('shows the streak, progress, what is owned and earned', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 16);
      await tester.pumpWidget(
        app(StreakRewardsScreen(today: day(17)), services),
      );

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('rewards-streak')))
            .textSpan!
            .toPlainText(),
        '16  day streak',
      );
      expect(find.text('Best streak: 16 days'), findsOneWidget);
      expect(find.text('Next: Dusk theme'), findsOneWidget);
      expect(find.text('5 days to go'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        closeTo(2 / 7, 0.001),
        reason: 'day 16 between 14 and 21',
      );
      expect(
        find.text("Solve today's puzzle to reach day 17."),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('1 Free hint'), findsOneWidget);
      expect(find.bySemanticsLabel('1 Streak freeze'), findsOneWidget);

      expect(hasText(milestone(3), 'Day 3 · Earned'), isTrue);
      expect(hasText(milestone(7), 'Day 7 · Earned'), isTrue);
      expect(hasText(milestone(14), 'Day 14 · Earned'), isTrue);
      expect(hasText(milestone(21), 'Day 21 · 5 days to go'), isTrue);
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(3));

      // It updates live: use the hint, then solve today's puzzle.
      await services.rewards.spendHint();
      await services.completeDaily(day(17));
      await tester.pump();
      expect(find.bySemanticsLabel('0 Free hints'), findsOneWidget);
      expect(find.text('4 days to go'), findsOneWidget);
      expect(
        find.text('Today is done. Come back tomorrow to keep it going.'),
        findsOneWidget,
      );
    });

    testWidgets('after a lost streak, earned milestones stay earned', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 7);
      // Days 8-9 missed; a new streak of 1 on day 10.
      await services.completeDaily(day(10));
      await tester.pumpWidget(
        app(StreakRewardsScreen(today: day(10)), services),
      );
      expect(find.text('Best streak: 7 days'), findsOneWidget);
      expect(find.text('Next: Free hint'), findsOneWidget);
      expect(find.text('2 days to go'), findsOneWidget);
      expect(
        hasText(
          milestone(3),
          'Day 3 · Earned · reach it again for a free hint',
        ),
        isTrue,
      );
      expect(
        hasText(
          milestone(7),
          'Day 7 · Earned · reach it again for a free hint',
        ),
        isTrue,
      );
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    });

    testWidgets('explains a waiting freeze, and lists the badge', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 30);
      // Day 31 missed.
      await tester.pumpWidget(
        app(StreakRewardsScreen(today: day(32)), services),
      );
      expect(
        find.text(
          'You missed yesterday. Solve today and a streak freeze keeps '
          'your streak.',
        ),
        findsOneWidget,
      );
      expect(find.text('Steady flame badge'), findsOneWidget);
      expect(find.text('Earned with a 30-day streak'), findsOneWidget);
      expect(find.text('Next: Free hint'), findsOneWidget);
      expect(find.text('7 days to go'), findsOneWidget);
    });

    testWidgets('spells out the rules and links to the calendar', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 2);
      await tester.pumpWidget(
        app(StreakRewardsScreen(today: day(2)), services),
      );
      await tester.scrollUntilVisible(
        find.textContaining('Everything you earn is yours to keep'),
        200,
      );
      expect(find.textContaining('each day counts once'), findsOneWidget);
      expect(
        find.textContaining('A freeze is used by itself to cover one missed'),
        findsOneWidget,
      );
      expect(find.textContaining('two days in a row'), findsOneWidget);

      await tester.tap(find.byTooltip('Streak calendar'));
      await tester.pumpAndSettle();
      expect(find.text('January 2026'), findsOneWidget);
      expect(find.bySemanticsLabel('2, solved, today'), findsOneWidget);
    });
  });

  group('RewardUnlockedBanner', () {
    testWidgets('names the reward and pops in after a moment', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: ResultsCard(
              stats: const [ResultStat(label: 'Time', value: '4:05')],
              footer: RewardUnlockedBanner(
                rewards: const [
                  GrantedReward(day: 7, reward: StreakReward.theme('forest')),
                ],
                onTap: () => taps++,
              ),
            ),
          ),
          GameServices.inMemory(),
        ),
      );
      expect(find.text('Reward unlocked!'), findsOneWidget);
      expect(find.text('Forest theme'), findsOneWidget);
      expect(
        find.text('Day 7 streak · A new look. Pick it in Settings.'),
        findsOneWidget,
      );
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.byKey(const ValueKey('reward-banner')),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      expect(opacity(), 0, reason: 'the results come first');
      await tester.pump(const Duration(milliseconds: 800));
      expect(opacity(), 0);
      await tester.pumpAndSettle();
      expect(opacity(), 1);

      await tester.tap(find.byKey(const ValueKey('reward-banner')));
      expect(taps, 1);
    });

    testWidgets('lists several rewards together', (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: RewardUnlockedBanner(
              rewards: [
                GrantedReward(day: 30, reward: StreakReward.theme('ember')),
                GrantedReward(
                  day: 30,
                  reward: StreakReward.badge('streak30', name: 'Steady flame'),
                ),
              ],
            ),
          ),
          GameServices.inMemory(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ember theme + Steady flame badge'), findsOneWidget);
      expect(find.text('For your 30-day streak.'), findsOneWidget);
      expect(find.byIcon(Icons.card_giftcard_rounded), findsOneWidget);
    });

    testWidgets('is simply there with reduce motion', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: RewardUnlockedBanner(
              rewards: [GrantedReward(day: 3, reward: StreakReward.hints())],
            ),
          ),
          GameServices.inMemory(),
        ),
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(find.text('Free hint'), findsOneWidget);
    });
  });

  group('ThemePicker', () {
    Finder tile(String id) => find.byKey(ValueKey('theme-$id'));

    testWidgets('locked themes show their day and cannot be picked', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await tester.pumpWidget(
        app(const Scaffold(body: ThemePicker()), services),
      );

      expect(find.text('Midnight'), findsOneWidget);
      expect(find.text('In use'), findsOneWidget);
      expect(
        find.descendant(
          of: tile('forest'),
          matching: find.text('Day 7 streak'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile('dusk'), matching: find.text('Day 21 streak')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile('ember'),
          matching: find.text('Day 30 streak'),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(3));
      expect(
        find.bySemanticsLabel(
          'Forest theme, locked, unlocks with a 7-day streak',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Midnight theme, selected'), findsOneWidget);

      await tester.tap(tile('ember'));
      await tester.pump();
      expect(services.settings.themeId, isNull, reason: 'nothing was picked');
      expect(services.theme.id, 'midnight');
      expect(
        find.text('Ember unlocks with a 30-day daily streak.'),
        findsOneWidget,
      );
    });

    testWidgets('unlocked themes can be picked, and the choice is saved', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final store = MemoryStore();
      final services = GameServices.inMemory(store: store);
      await tester.pumpWidget(
        app(const Scaffold(body: ThemePicker()), services),
      );
      // Unlocking while the picker is open updates it.
      await solveDays(services, 1, 7);
      await tester.pump();
      expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(2));
      expect(find.bySemanticsLabel('Forest theme, unlocked'), findsOneWidget);

      await tester.tap(tile('forest'));
      await tester.pumpAndSettle();
      expect(services.settings.themeId, 'forest');
      expect(services.theme.id, 'forest');
      expect(
        find.descendant(of: tile('forest'), matching: find.text('In use')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Forest theme, selected'), findsOneWidget);
      expect(GameServices.inMemory(store: store).theme.id, 'forest');

      await tester.tap(tile('midnight'));
      await tester.pumpAndSettle();
      expect(services.theme.id, 'midnight');
    });
  });

  group('calendar', () {
    testWidgets('marks a day that a streak freeze covered', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await solveDays(services, 1, 14);
      await tester.pumpWidget(app(DailyStreakScreen(today: day(16)), services));
      expect(find.text('Freeze'), findsNothing, reason: 'none used yet');

      // Day 15 was missed; solving day 16 spends the freeze.
      await services.completeDaily(day(16));
      await tester.pump();
      expect(find.bySemanticsLabel('15, streak freeze used'), findsOneWidget);
      expect(find.bySemanticsLabel('16, solved, today'), findsOneWidget);
      expect(find.text('Freeze'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('calendar-day-15')),
          matching: find.byIcon(Icons.ac_unit_rounded),
        ),
        findsOneWidget,
      );
    });
  });
}
