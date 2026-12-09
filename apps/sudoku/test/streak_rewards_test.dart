import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/game/game_controller.dart';

import 'sudoku_services.dart';

final today = DateTime(2026, 11, 24, 10);

void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Services for a player who has already seen the first-run tutorial.
Future<GameServices> returningPlayer({KeyValueStore? store}) async {
  final services = sudokuServices(store: store);
  await services.settings.setTutorialSeen(true);
  return services;
}

/// Solves the daily puzzle on [count] days in a row, the last one being
/// [daysAgo] days before [today] (1 = yesterday).
Future<void> giveStreak(
  GameServices services,
  int count, {
  int daysAgo = 1,
}) async {
  for (var k = count - 1; k >= 0; k--) {
    await services.completeDaily(
      DateTime(today.year, today.month, today.day - daysAgo - k, 20),
    );
  }
}

/// Saves today's daily puzzle with one cell left. Returns that cell and the
/// digit that goes in it.
Future<(int, int)> saveAlmostSolvedDaily(GameServices services) async {
  final c = await GameController.daily(services, today);
  final empties = [
    for (var i = 0; i < 81; i++)
      if (c.game.values[i] == 0) i,
  ];
  for (final i in empties.skip(1)) {
    c.game.enterDigit(i, c.game.solution[i]);
  }
  await c.save();
  final last = empties.first;
  final answer = c.game.solution[last];
  c.dispose();
  return (last, answer);
}

Future<void> winDaily(WidgetTester tester, (int, int) lastMove) async {
  await tester.tap(find.text('Daily puzzle'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('cell-${lastMove.$1}')));
  await tester.pump();
  await tester.tap(find.byKey(ValueKey('pad-${lastMove.$2}')));
  await tester.pumpAndSettle();
  expect(find.text('Daily puzzle solved'), findsOneWidget);
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

String shownStreak(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('streak-count'))).data!;

/// The colors the app is drawn in right now.
CalmColors appColors(WidgetTester tester) =>
    CalmColors.of(tester.element(find.byType(Scaffold).first));

void main() {
  group('home screen streak counter', () {
    testWidgets('shows the streak and opens the rewards screen', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await giveStreak(services, 4);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );

      expect(shownStreak(tester), '4');
      expect(find.text('day streak'), findsOneWidget);
      expect(find.text('3 days to go · Forest theme'), findsOneWidget);

      await tester.tap(find.byType(StreakCounter));
      await tester.pumpAndSettle();
      expect(find.text('Streak rewards'), findsOneWidget);
      expect(find.text('Next: Forest theme'), findsOneWidget);
      expect(find.bySemanticsLabel('1 Free hint'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('New game'), findsOneWidget);
    });

    testWidgets('a new player starts at zero', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      expect(shownStreak(tester), '0');
      expect(
        find.text('Solve the daily puzzle to start a streak'),
        findsOneWidget,
      );
    });

    testWidgets('a daily win unlocks a reward, then the counter counts up', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await giveStreak(services, 2);
      final lastMove = await saveAlmostSolvedDaily(services);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      expect(shownStreak(tester), '2');
      expect(services.rewards.hints, 0);

      await winDaily(tester, lastMove);

      // The claim moment on the results card.
      expect(find.text('Reward unlocked!'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('reward-banner')),
          matching: find.text('Free hint'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Day 3 streak · Reveals a cell without watching an ad.'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ResultsCard),
          matching: find.byType(RewardUnlockedBanner),
        ),
        findsOneWidget,
      );
      expect(services.rewards.hints, 1, reason: 'already in the bank');

      // Back home, the counter goes from 2 to 3 while the player watches.
      await tester.tap(find.text('Home'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(shownStreak(tester), '2');
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.binding.hasScheduledFrame, isTrue, reason: 'animating');
      await tester.pumpAndSettle();
      expect(shownStreak(tester), '3');
      expect(find.text('4 days to go · Forest theme'), findsOneWidget);
      expect(find.text('Solved today · come back tomorrow'), findsOneWidget);
    });

    testWidgets('the reward banner leads to the rewards screen, then home', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await giveStreak(services, 6);
      final lastMove = await saveAlmostSolvedDaily(services);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await winDaily(tester, lastMove);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('reward-banner')),
          matching: find.text('Forest theme'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('reward-banner')));
      await tester.pumpAndSettle();
      expect(find.text('Streak rewards'), findsOneWidget);
      expect(find.text('Day 7 · Earned'), findsOneWidget);
      expect(find.text('Next: Streak freeze'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('New game'), findsOneWidget);
      expect(shownStreak(tester), '7');
    });

    testWidgets('an ordinary day shows no reward banner', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await giveStreak(services, 4);
      final lastMove = await saveAlmostSolvedDaily(services);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await winDaily(tester, lastMove);
      expect(find.text('Reward unlocked!'), findsNothing);
      expect(find.byType(RewardUnlockedBanner), findsNothing);
      expect(services.streak.currentStreak(today), 5);
    });
  });

  group('streak freeze', () {
    testWidgets('saves the streak after one missed day and says so', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      // 14 days ending the day before yesterday: yesterday was missed.
      await giveStreak(services, 14, daysAgo: 2);
      expect(services.streak.freezes, 1);
      final lastMove = await saveAlmostSolvedDaily(services);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      expect(shownStreak(tester), '14');
      expect(
        find.text('Freeze ready · solve today to keep your streak'),
        findsOneWidget,
      );

      await winDaily(tester, lastMove);
      expect(
        find.text('A streak freeze covered the day you missed.'),
        findsOneWidget,
      );
      expect(services.streak.currentStreak(today), 15);
      expect(services.streak.freezes, 0);

      await tester.tap(find.text('Streak rewards'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('0 Streak freezes'), findsOneWidget);
      await tester.tap(find.byTooltip('Streak calendar'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('23, streak freeze used'), findsOneWidget);
      expect(find.bySemanticsLabel('24, solved, today'), findsOneWidget);
    });

    testWidgets('two missed days end the streak but rewards stay', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await giveStreak(services, 14, daysAgo: 3);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      expect(shownStreak(tester), '0');

      await tester.tap(find.byType(StreakCounter));
      await tester.pumpAndSettle();
      expect(find.text('Best streak: 14 days'), findsOneWidget);
      expect(find.bySemanticsLabel('1 Free hint'), findsOneWidget);
      expect(find.bySemanticsLabel('1 Streak freeze'), findsOneWidget);
      expect(
        find.text('Day 7 · Earned · reach it again for a free hint'),
        findsOneWidget,
      );
      expect(services.rewards.isThemeUnlocked('forest'), isTrue);
    });
  });

  group('free hints', () {
    testWidgets('are used before any ad is shown', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      final ads = services.ads as FakeAdService;
      await giveStreak(services, 3);
      expect(services.rewards.hints, 1);
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 11,
      );
      c.dispose();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('1 FREE'), findsOneWidget);
      expect(find.text('1 HINT'), findsOneWidget);
      expect(find.text('AD'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('action-hint')));
      await tester.pumpAndSettle();
      expect(ads.rewardedShown, isEmpty, reason: 'the free hint skips the ad');
      expect(services.rewards.hints, 0);
      expect(GameController.peekSavedGame(services)!.hintsUsed, 1);
      expect(find.text('1 FREE'), findsNothing);
      expect(find.text('1 HINT'), findsNothing);
      expect(find.text('AD'), findsNWidgets(2), reason: 'hint + auto notes');

      // The next hint is back to the (fake) ad.
      await tester.tap(find.byKey(const ValueKey('action-hint')));
      await tester.pumpAndSettle();
      expect(ads.rewardedShown, ['hint']);
      expect(GameController.peekSavedGame(services)!.hintsUsed, 2);
      await closeApp(tester);
    });

    testWidgets('auto notes spends a free hint after confirm', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      final ads = services.ads as FakeAdService;
      await giveStreak(services, 3);
      expect(services.rewards.hints, 1);
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 11,
      );
      c.dispose();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('1 HINT'), findsOneWidget);
      final target = GameController.peekSavedGame(services)!.values.indexOf(0);
      await tester.tap(find.byKey(ValueKey('cell-$target')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('action-auto-notes')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('auto-notes-confirm')));
      await tester.pumpAndSettle();

      expect(ads.rewardedShown, isEmpty, reason: 'banked hint skips the ad');
      expect(services.rewards.hints, 0);
      expect(GameController.peekSavedGame(services)!.hintsUsed, 1);
      expect(
        GameController.peekSavedGame(services)!.notes.any((n) => n != 0),
        isTrue,
      );
      expect(find.text('1 HINT'), findsNothing);
      expect(find.text('AD'), findsNWidgets(2));
      await closeApp(tester);
    });
  });

  group('color themes', () {
    Finder tile(String id) => find.byKey(ValueKey('theme-$id'));

    testWidgets('only unlocked themes can be chosen, and the choice sticks', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final store = MemoryStore();
      final services = await returningPlayer(store: store);
      await giveStreak(services, 7);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      expect(appColors(tester), CalmColors.rain, reason: "the game's own look");

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Color theme'), findsOneWidget);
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
      expect(
        find.descendant(
          of: tile('forest'),
          matching: find.textContaining('Day'),
        ),
        findsNothing,
        reason: 'unlocked by the 7-day streak',
      );

      // Locked: a message, and nothing changes.
      await tester.tap(tile('dusk'));
      await tester.pumpAndSettle();
      expect(
        find.text('Dusk unlocks with a 21-day daily streak.'),
        findsOneWidget,
      );
      expect(appColors(tester), CalmColors.rain);
      expect(services.settings.themeId, isNull, reason: 'nothing was picked');

      // Unlocked: the whole app changes color.
      await tester.tap(tile('forest'));
      await tester.pumpAndSettle();
      expect(appColors(tester), CalmColors.forest);
      expect(
        Theme.of(tester.element(find.text('Settings'))).scaffoldBackgroundColor,
        CalmColors.forest.background,
      );

      // The look the family's games used to start with is still there.
      await tester.tap(tile('midnight'));
      await tester.pumpAndSettle();
      expect(appColors(tester), CalmColors.calm);
      await tester.tap(tile('forest'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(appColors(tester), CalmColors.forest);

      // Still Forest after the app is closed and opened again.
      await closeApp(tester);
      final reopened = await returningPlayer(store: store);
      await tester.pumpWidget(
        SudokuApp(services: reopened, clock: () => today),
      );
      expect(appColors(tester), CalmColors.forest);
    });

    testWidgets('the board is drawn in the chosen theme', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await giveStreak(services, 7);
      await services.settings.setThemeId('forest');
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 11,
      );
      final empty = c.game.values.indexOf(0);
      final answer = c.game.solution[empty];
      final given = c.game.values.indexWhere((v) => v != 0);
      final givenDigit = c.game.values[given];
      c.dispose();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('cell-$empty')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('pad-$answer')));
      await tester.pumpAndSettle();

      Color digitColor(int cell, int digit) => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(ValueKey('cell-$cell')),
              matching: find.text('$digit'),
            ),
          )
          .style!
          .color!;
      expect(digitColor(empty, answer), CalmColors.forest.accent);
      expect(digitColor(given, givenDigit), CalmColors.forest.text);
      expect(appColors(tester).background, CalmColors.forest.background);
      await closeApp(tester);
    });

    testWidgets('a theme that is not unlocked is never applied', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await services.settings.setThemeId('ember');
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      expect(appColors(tester), CalmColors.rain);
    });
  });

  testWidgets('"Reset statistics" clears the streak but keeps rewards', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await giveStreak(services, 14);
    await services.settings.setThemeId('forest');
    await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
    expect(shownStreak(tester), '14');

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Reset statistics'), 300);
    await tester.ensureVisible(find.text('Reset statistics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset statistics'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rewards you earned'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(services.streak.currentStreak(today), 0);
    expect(services.streak.bestStreak, 0);
    expect(services.rewards.hints, 1);
    expect(services.rewards.freezes, 1);
    expect(services.rewards.isThemeUnlocked('forest'), isTrue);
    expect(appColors(tester), CalmColors.forest);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(shownStreak(tester), '0');
  });

  group('GameController', () {
    Future<GameOutcome> solve(GameController c) async {
      while (c.hintTarget != null) {
        c.applyHint(c.hintTarget!);
      }
      for (var k = 0; k < 20 && c.outcome == null; k++) {
        await Future<void>.delayed(Duration.zero);
      }
      return c.outcome!;
    }

    test('a daily win reports the streak and its reward, once', () async {
      final services = sudokuServices();
      await giveStreak(services, 2);

      final first = await GameController.daily(services, today);
      final outcome = await solve(first);
      expect(outcome.dailyStreak, 3);
      expect(outcome.streakFreezeUsed, isFalse);
      expect(outcome.rewards.single.day, 3);
      expect(outcome.rewards.single.reward, const StreakReward.hints());
      expect(services.rewards.hints, 1);
      first.dispose();

      // Solving the same day's puzzle again earns nothing more.
      final again = await GameController.daily(services, today);
      final repeat = await solve(again);
      expect(repeat.dailyStreak, 3);
      expect(repeat.rewards, isEmpty);
      expect(services.rewards.hints, 1);
      again.dispose();
    });

    test('a puzzle finished after midnight counts for its own date', () async {
      final services = sudokuServices();
      // Started late on Nov 23 and still open when Nov 24 arrives.
      final late = await GameController.daily(
        services,
        DateTime(2026, 11, 23, 23, 55),
      );
      final outcome = await solve(late);
      expect(outcome.dailyStreak, 1);
      expect(services.streak.isCompleted(DateTime(2026, 11, 23)), isTrue);
      expect(services.streak.isCompleted(DateTime(2026, 11, 24)), isFalse);
      late.dispose();

      // Nov 24's own puzzle can still be played, making it two in a row.
      final next = await GameController.daily(
        services,
        DateTime(2026, 11, 24, 0, 5),
      );
      expect((await solve(next)).dailyStreak, 2);
      next.dispose();
    });

    test('ordinary games never touch the streak or rewards', () async {
      final services = sudokuServices();
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 2,
      );
      c.resumeTimer();
      final outcome = await solve(c);
      expect(outcome.dailyStreak, isNull);
      expect(outcome.rewards, isEmpty);
      expect(services.streak.totalCompleted, 0);
      c.dispose();
    });
  });
}
