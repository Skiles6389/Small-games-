import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/game/game_controller.dart';
import 'package:sudoku/game/sudoku_game.dart';
import 'package:sudoku/screens/win_screen.dart';
import 'package:sudoku/widgets/action_bar.dart';
import 'package:sudoku/widgets/number_pad.dart';
import 'package:sudoku/widgets/sudoku_board.dart';

import 'sudoku_services.dart';

final today = DateTime(2026, 11, 24, 10);

void usePhoneScreen(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Services for a player who has seen the tutorial and plays with the
/// 3-mistake limit. [ads] defaults to the instant fake.
Future<GameServices> player({AdService? ads, int mistakeLimit = 3}) async {
  final GameServices services;
  if (ads == null) {
    services = sudokuServices();
  } else {
    final store = MemoryStore();
    services = GameServices(
      gameId: 'sudoku',
      store: store,
      ads: ads,
      purchases: FakePurchaseService(store),
      haptics: RecordingHaptics(),
    );
  }
  await services.settings.setTutorialSeen(true);
  await services.settings.setMistakeLimit(mistakeLimit);
  return services;
}

FakeAdService fakeAds(GameServices services) => services.ads as FakeAdService;

Finder cell(int i) => find.byKey(ValueKey('cell-$i'));
Finder pad(int d) => find.byKey(ValueKey('pad-$d'));
Finder strip() => find.byKey(const ValueKey('banner-strip'));
final extraLifeButton = find.byKey(const ValueKey('extra-life'));
final restartButton = find.byKey(const ValueKey('restart-puzzle'));
final newGameButton = find.byKey(const ValueKey('new-game'));

String mistakes(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('mistakes'))).data!;

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Opens a fixed-seed Easy game through "Continue".
Future<SudokuGame> openGame(
  WidgetTester tester,
  GameServices services, {
  int seed = 11,
}) async {
  final c = await GameController.newGame(services, Difficulty.easy, seed: seed);
  c.dispose();
  await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
  // On small screens the home screen scrolls.
  await tester.ensureVisible(find.textContaining('Continue'));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Continue'));
  await tester.pumpAndSettle();
  return GameController.peekSavedGame(services)!;
}

List<int> emptyCells(SudokuGame game) => [
  for (var i = 0; i < 81; i++)
    if (game.values[i] == 0) i,
];

/// Enters a wrong digit in the next still-empty cell.
Future<void> blunder(WidgetTester tester, GameServices services) async {
  final game = GameController.peekSavedGame(services)!;
  final i = game.values.indexOf(0);
  final wrong = [
    for (var d = 1; d <= 9; d++)
      if (d != game.solution[i] && game.correctCount(d) < 9) d,
  ].first;
  await tester.tap(cell(i));
  await tester.pump();
  await tester.tap(pad(wrong));
  await tester.pump(const Duration(milliseconds: 250));
}

/// Makes mistakes until the game is over.
Future<void> loseGame(WidgetTester tester, GameServices services) async {
  while (find.text('Out of mistakes').evaluate().isEmpty) {
    await blunder(tester, services);
    await tester.pumpAndSettle();
  }
}

/// A rewarded video that stays open until the test closes it.
class HeldOpenAds extends FakeAdService {
  HeldOpenAds() : super(rewardedDuration: Duration.zero);

  final List<Completer<RewardedAdResult>> open = [];

  @override
  Future<RewardedAdResult> showRewarded(
    BuildContext context, {
    required String placement,
  }) {
    rewardedShown.add(placement);
    final completer = Completer<RewardedAdResult>();
    open.add(completer);
    return completer.future;
  }
}

void main() {
  group('extra life', () {
    testWidgets('game over offers a video for an extra life, once per puzzle', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await openGame(tester, services);
      await loseGame(tester, services);

      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(
        find.descendant(
          of: extraLifeButton,
          matching: find.text('Watch a video for an extra life'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('One extra life per puzzle'),
        findsOneWidget,
        reason: 'the limit is stated up front',
      );
      expect(restartButton, findsOneWidget);
      expect(newGameButton, findsOneWidget);
      expect(tester.widget<FilledButton>(extraLifeButton), isNotNull);
      expect(tester.widget<OutlinedButton>(restartButton), isNotNull);
      expect(mistakes(tester), 'Mistakes  3/3');
    });

    testWidgets('video watched: one more mistake, same board carries on', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await openGame(tester, services);
      await loseGame(tester, services);
      final before = GameController.peekSavedGame(services)!;

      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();

      expect(fakeAds(services).rewardedShown, ['extra_life']);
      expect(find.text('Out of mistakes'), findsNothing);
      expect(mistakes(tester), 'Mistakes  3/4');
      expect(find.byKey(const ValueKey('extra-life-badge')), findsOneWidget);
      final after = GameController.peekSavedGame(services)!;
      expect(after.values, before.values, reason: 'the same board');
      expect(after.notes, before.notes);
      expect(after.puzzle.givens, before.puzzle.givens);
      expect(after.mistakes, 3, reason: 'mistakes are not wiped');
      expect(after.extraLivesUsed, 1);
      expect(after.isFailed, isFalse);

      // Play really does carry on: the clock runs and moves are accepted.
      final time = after.elapsedSeconds;
      await tester.pump(const Duration(seconds: 3));
      expect(
        GameController.peekSavedGame(services)!.elapsedSeconds,
        greaterThan(time),
      );
      final i = after.values.indexOf(0);
      await tester.tap(cell(i));
      await tester.pump();
      await tester.tap(pad(after.solution[i]));
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        GameController.peekSavedGame(services)!.values[i],
        after.solution[i],
      );
      await closeApp(tester);
    });

    testWidgets('video closed early: no life, and a friendly note', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      fakeAds(services).nextRewardedResult = RewardedAdResult.dismissed;
      await openGame(tester, services);
      await loseGame(tester, services);

      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();

      expect(
        find.text('Out of mistakes'),
        findsOneWidget,
        reason: 'still over',
      );
      expect(mistakes(tester), 'Mistakes  3/3');
      expect(
        find.text('No extra life this time. The video has to play to the end.'),
        findsOneWidget,
      );
      final game = GameController.peekSavedGame(services)!;
      expect(game.isFailed, isTrue);
      expect(game.extraLivesUsed, 0, reason: 'the life was not spent');

      // The offer still stands, and this time the video is watched.
      fakeAds(services).nextRewardedResult = RewardedAdResult.rewarded;
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsNothing);
      expect(mistakes(tester), 'Mistakes  3/4');
      expect(find.byKey(const ValueKey('extra-life-note')), findsNothing);
      expect(fakeAds(services).rewardedShown, ['extra_life', 'extra_life']);
      await closeApp(tester);
    });

    testWidgets('no video available: no life, and a friendly note', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      fakeAds(services).nextRewardedResult = RewardedAdResult.unavailable;
      await openGame(tester, services);
      await loseGame(tester, services);

      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();

      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(
        find.text(
          'No video is available right now. Check your connection and try '
          'again in a moment.',
        ),
        findsOneWidget,
      );
      expect(GameController.peekSavedGame(services)!.extraLivesUsed, 0);
      expect(restartButton, findsOneWidget, reason: 'other ways out remain');
      expect(newGameButton, findsOneWidget);
    });

    testWidgets('only one extra life per puzzle', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      await openGame(tester, services);
      await loseGame(tester, services);
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();

      // The fourth mistake ends the game again, this time for good.
      await loseGame(tester, services);
      expect(mistakes(tester), 'Mistakes  4/4');
      expect(extraLifeButton, findsNothing);
      expect(find.text('Watch a video for an extra life'), findsNothing);
      expect(find.byKey(const ValueKey('extra-life-used')), findsOneWidget);
      expect(
        find.textContaining("You've used this puzzle's extra life"),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(restartButton), isNotNull);
      expect(newGameButton, findsOneWidget);
      expect(fakeAds(services).rewardedShown, [
        'extra_life',
      ], reason: 'no second video was offered');

      // It stays that way after leaving and coming back.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('extra-life-used')), findsOneWidget);
      expect(extraLifeButton, findsNothing);
    });

    testWidgets('restart starts the same puzzle over, with a fresh life', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = await openGame(tester, services);
      await loseGame(tester, services);
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      await loseGame(tester, services);

      await tester.tap(restartButton);
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsNothing);
      expect(mistakes(tester), 'Mistakes  0/3');
      final restarted = GameController.peekSavedGame(services)!;
      expect(restarted.values, game.puzzle.givens);
      expect(restarted.extraLivesUsed, 0);

      await loseGame(tester, services);
      expect(extraLifeButton, findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('new game leaves the lost puzzle for a fresh one', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      final lost = await openGame(tester, services);
      await loseGame(tester, services);

      await tester.tap(newGameButton);
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsNothing);
      expect(mistakes(tester), 'Mistakes  0/3');
      final fresh = GameController.peekSavedGame(services)!;
      expect(fresh.puzzle.difficulty, Difficulty.easy);
      expect(fresh.puzzle.givens, isNot(lost.puzzle.givens));
      expect(fresh.mistakes, 0);
      expect(fakeAds(services).rewardedShown, isEmpty);

      // Back goes home, not to the lost game, and "Continue" is the new
      // puzzle (the lost one did not save itself over it on the way out).
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('New game'), findsOneWidget);
      final saved = GameController.peekSavedGame(services)!;
      expect(saved.puzzle.givens, fresh.puzzle.givens);
      expect(saved.isFailed, isFalse);
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsNothing);
      await closeApp(tester);
    });

    testWidgets('a daily puzzle offers the extra life but no "New game"', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.text('Daily puzzle'));
      await tester.pumpAndSettle();
      final daily = GameController.peekDailyGame(services, today)!;
      for (final i in emptyCells(daily).take(3)) {
        await tester.tap(cell(i));
        await tester.pump();
        await tester.tap(pad(daily.solution[i] % 9 + 1));
        await tester.pumpAndSettle();
      }
      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(extraLifeButton, findsOneWidget);
      expect(restartButton, findsOneWidget);
      expect(newGameButton, findsNothing);

      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(mistakes(tester), 'Mistakes  3/4');
      await closeApp(tester);
    });

    testWidgets('a quick double tap opens only one video', (tester) async {
      usePhoneScreen(tester);
      final ads = HeldOpenAds();
      final services = await player(ads: ads);
      await openGame(tester, services);
      await loseGame(tester, services);

      await tester.tap(extraLifeButton);
      await tester.tap(extraLifeButton);
      await tester.pump();
      expect(ads.open, hasLength(1));

      ads.open.single.complete(RewardedAdResult.rewarded);
      await tester.pumpAndSettle();
      expect(mistakes(tester), 'Mistakes  3/4');
      expect(GameController.peekSavedGame(services)!.extraLivesUsed, 1);
      await closeApp(tester);
    });

    testWidgets('players who removed ads get the life without a video', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await services.purchases.buyRemoveAds();
      await openGame(tester, services);
      await loseGame(tester, services);

      expect(find.text('Use your extra life'), findsOneWidget);
      expect(find.text('Watch a video for an extra life'), findsNothing);
      expect(find.text('One extra life per puzzle'), findsOneWidget);
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(mistakes(tester), 'Mistakes  3/4');
      expect(fakeAds(services).rewardedShown, isEmpty);

      // Still only one.
      await loseGame(tester, services);
      expect(extraLifeButton, findsNothing);
    });

    testWidgets('the web placeholder video plays through the whole flow', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player(
        ads: FakeAdService(rewardedDuration: const Duration(seconds: 5)),
      );
      await openGame(tester, services);
      await loseGame(tester, services);

      // Close it early first: no life.
      await tester.tap(extraLifeButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Video ad placeholder'), findsOneWidget);
      await tester.tap(find.text('Close early'));
      await tester.pumpAndSettle();
      expect(find.text('Out of mistakes'), findsOneWidget);
      expect(find.byKey(const ValueKey('extra-life-note')), findsOneWidget);

      // Then watch it to the end: the game carries on.
      await tester.tap(extraLifeButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Reward in 4'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Video ad placeholder'), findsNothing);
      expect(find.text('Out of mistakes'), findsNothing);
      expect(mistakes(tester), 'Mistakes  3/4');
      await closeApp(tester);
    });
  });

  group('hints', () {
    testWidgets('a video closed early gives no hint, with a message', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player(mistakeLimit: 0);
      await openGame(tester, services);
      final hint = find.byKey(const ValueKey('action-hint'));

      fakeAds(services).nextRewardedResult = RewardedAdResult.dismissed;
      await tester.tap(hint);
      await tester.pumpAndSettle();
      expect(GameController.peekSavedGame(services)!.hintsUsed, 0);
      expect(
        find.text('No hint this time. The video has to play to the end.'),
        findsOneWidget,
      );

      fakeAds(services).nextRewardedResult = RewardedAdResult.unavailable;
      await tester.tap(hint);
      await tester.pumpAndSettle();
      expect(GameController.peekSavedGame(services)!.hintsUsed, 0);
      expect(
        find.text(
          'No video is available right now. Please try again in a moment.',
        ),
        findsOneWidget,
      );

      fakeAds(services).nextRewardedResult = RewardedAdResult.rewarded;
      await tester.tap(hint);
      await tester.pumpAndSettle();
      expect(GameController.peekSavedGame(services)!.hintsUsed, 1);
      expect(fakeAds(services).rewardedShown, ['hint', 'hint', 'hint']);
      await closeApp(tester);
    });

    testWidgets('auto notes uses the same video path when out of free hints', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player(mistakeLimit: 0);
      final board = await openGame(tester, services);
      final target = board.values.indexOf(0);
      final autoNotes = find.byKey(const ValueKey('action-auto-notes'));
      await tester.tap(find.byKey(ValueKey('cell-$target')));
      await tester.pump();

      fakeAds(services).nextRewardedResult = RewardedAdResult.dismissed;
      await tester.tap(autoNotes);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('auto-notes-confirm')));
      await tester.pumpAndSettle();
      expect(GameController.peekSavedGame(services)!.hintsUsed, 0);
      expect(
        GameController.peekSavedGame(services)!.notes.every((n) => n == 0),
        isTrue,
      );
      expect(
        find.text('No hint this time. The video has to play to the end.'),
        findsOneWidget,
      );

      fakeAds(services).nextRewardedResult = RewardedAdResult.rewarded;
      await tester.tap(autoNotes);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('auto-notes-confirm')));
      await tester.pumpAndSettle();
      expect(GameController.peekSavedGame(services)!.hintsUsed, 1);
      expect(
        GameController.peekSavedGame(services)!.notes.any((n) => n != 0),
        isTrue,
      );
      expect(fakeAds(services).rewardedShown, ['hint', 'hint']);
      await closeApp(tester);
    });
  });

  group('banner', () {
    /// The widgets the banner must stay clear of.
    Map<String, Rect> gameRects(WidgetTester tester) => {
      'board': tester.getRect(find.byType(SudokuBoard)),
      'action buttons': tester.getRect(find.byType(ActionBar)),
      'number pad': tester.getRect(find.byType(NumberPad)),
      'back button': tester.getRect(find.byType(BackButton)),
      'pause button': tester.getRect(find.byTooltip('Pause')),
      'settings button': tester.getRect(find.byTooltip('Settings')),
      'mistake counter': tester.getRect(find.byKey(const ValueKey('mistakes'))),
    };

    for (final size in const [Size(390, 844), Size(360, 640), Size(320, 568)]) {
      for (final larger in [false, true]) {
        final name =
            '${size.width.toInt()}x${size.height.toInt()}'
            '${larger ? ' with larger text' : ''}';
        testWidgets('has its own strip, clear of the game ($name)', (
          tester,
        ) async {
          usePhoneScreen(tester, size: size);
          final services = await player();
          await services.settings.setLargerText(larger);
          await openGame(tester, services);

          expect(find.text('Banner ad placeholder'), findsOneWidget);
          final banner = tester.getRect(strip());
          expect(banner.height, greaterThanOrEqualTo(50));
          expect(banner.height, lessThanOrEqualTo(60), reason: 'small');
          expect(banner.left, 0);
          expect(banner.width, size.width, reason: 'full width strip');

          final rects = gameRects(tester);
          rects.forEach((name, rect) {
            expect(
              banner.overlaps(rect),
              isFalse,
              reason: 'the banner covers the $name',
            );
          });
          // It sits at the top: under the app bar, above the board, and
          // nowhere near the number pad.
          expect(
            banner.top,
            greaterThanOrEqualTo(rects['back button']!.bottom),
          );
          expect(banner.bottom, lessThanOrEqualTo(rects['board']!.top));
          expect(
            rects['number pad']!.top - banner.bottom,
            greaterThan(200),
            reason: 'far from where the player taps most',
          );
          // And everything is on screen (overflows also fail the test).
          for (final rect in rects.values) {
            expect(rect.top, greaterThanOrEqualTo(0));
            expect(rect.bottom, lessThanOrEqualTo(size.height));
          }
          await closeApp(tester);
        });
      }
    }

    testWidgets('stays clear of the game-over and pause panels too', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await openGame(tester, services);
      final banner = tester.getRect(strip());

      await tester.tap(find.byTooltip('Pause'));
      await tester.pumpAndSettle();
      expect(tester.getRect(strip()), banner, reason: 'pausing moves nothing');
      final paused = tester.getRect(find.text('Resume'));
      expect(banner.overlaps(paused), isFalse);
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();

      await loseGame(tester, services);
      expect(tester.getRect(strip()), banner);
      for (final button in [extraLifeButton, restartButton, newGameButton]) {
        expect(banner.overlaps(tester.getRect(button)), isFalse);
      }
    });

    testWidgets('nothing moves when the ad finishes loading', (tester) async {
      usePhoneScreen(tester);
      final services = await player(
        ads: FakeAdService(
          rewardedDuration: Duration.zero,
          bannerLoadDelay: const Duration(seconds: 2),
        ),
      );
      await openGame(tester, services);

      // Still loading: the strip is already there, but empty.
      final banner = tester.getRect(strip());
      expect(banner.height, 60);
      final before = gameRects(tester);
      final ad = find.text('Banner ad placeholder', skipOffstage: false);
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.ancestor(of: ad, matching: find.byType(AnimatedOpacity)),
            )
            .opacity,
        0,
      );

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.ancestor(of: ad, matching: find.byType(AnimatedOpacity)),
            )
            .opacity,
        1,
      );
      expect(tester.getRect(strip()), banner);
      expect(gameRects(tester), before, reason: 'the game did not shift');
      await closeApp(tester);
    });

    testWidgets('folds away cleanly when no ad loads', (tester) async {
      usePhoneScreen(tester);
      final services = await player(
        ads: FakeAdService(
          rewardedDuration: Duration.zero,
          bannerLoadDelay: const Duration(seconds: 2),
          bannerLoads: false,
        ),
      );
      await openGame(tester, services);
      expect(strip(), findsOneWidget);
      final infoRowBefore = tester.getRect(
        find.byKey(const ValueKey('mistakes')),
      );

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(strip(), findsNothing);
      expect(find.text('Banner ad placeholder'), findsNothing);
      // No blank gap: the row under it has moved up into the space.
      final infoRow = tester.getRect(find.byKey(const ValueKey('mistakes')));
      expect(infoRowBefore.top - infoRow.top, 72);
      final appBarBottom = tester.getRect(find.byType(AppBar)).bottom;
      expect(infoRow.top - appBarBottom, lessThan(10));
      // The game is still whole and playable.
      final board = tester.getRect(find.byType(SudokuBoard));
      expect(board.width, board.height);
      expect(board.width, greaterThan(300));
      await blunder(tester, services);
      expect(mistakes(tester), 'Mistakes  1/3');
      await closeApp(tester);
    });

    testWidgets('is hidden entirely once Remove Ads is owned', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      await services.purchases.buyRemoveAds();
      await openGame(tester, services);

      expect(strip(), findsNothing);
      expect(find.text('Banner ad placeholder'), findsNothing);
      final appBarBottom = tester.getRect(find.byType(AppBar)).bottom;
      final infoRow = tester.getRect(find.byKey(const ValueKey('mistakes')));
      expect(
        infoRow.top - appBarBottom,
        lessThan(10),
        reason: 'no empty strip is left behind',
      );
      await closeApp(tester);
    });

    testWidgets('disappears as soon as Remove Ads is bought', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      await openGame(tester, services);
      expect(strip(), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Remove ads'), 300);
      await tester.ensureVisible(find.text('Remove ads'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(strip(), findsNothing);
      expect(find.text('Banner ad placeholder'), findsNothing);
      await closeApp(tester);
    });

    testWidgets('is only on the game screen', (tester) async {
      usePhoneScreen(tester);
      // First launch: the tutorial.
      final fresh = sudokuServices();
      await tester.pumpWidget(SudokuApp(services: fresh, clock: () => today));
      expect(find.text('Fill the grid'), findsOneWidget);
      expect(strip(), findsNothing);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // Home, settings, streak rewards.
      expect(find.text('New game'), findsOneWidget);
      expect(strip(), findsNothing);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(strip(), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(StreakCounter));
      await tester.pumpAndSettle();
      expect(strip(), findsNothing);
      await closeApp(tester);

      // The win celebration.
      await tester.pumpWidget(
        GameServicesScope(
          services: fresh,
          child: MaterialApp(
            theme: CalmTheme.build(),
            home: WinScreen(
              isDaily: false,
              today: today,
              outcome: const GameOutcome(
                seconds: 245,
                difficulty: Difficulty.medium,
                isNewBest: true,
                mistakes: 0,
                hintsUsed: 0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Solved!'), findsOneWidget);
      expect(strip(), findsNothing);
    });
  });

  group('full-screen ad', () {
    Future<void> pumpWin(WidgetTester tester, GameServices services) async {
      await tester.pumpWidget(
        GameServicesScope(
          services: services,
          child: MaterialApp(
            theme: CalmTheme.build(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => WinScreen(
                          isDaily: false,
                          today: today,
                          outcome: const GameOutcome(
                            seconds: 245,
                            difficulty: Difficulty.medium,
                            isNewBest: false,
                            mistakes: 0,
                            hintsUsed: 0,
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Win a game'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('comes after every third win, when leaving the results', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = sudokuServices();
      final ads = fakeAds(services);
      await pumpWin(tester, services);

      for (var win = 1; win <= 6; win++) {
        await tester.tap(find.text('Win a game'));
        await tester.pumpAndSettle();
        expect(find.text('Solved!'), findsOneWidget);
        expect(
          ads.interstitialsShown.length,
          (win - 1) ~/ 3,
          reason: 'never on top of the celebration (win $win)',
        );
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
        expect(find.text('Win a game'), findsOneWidget);
        expect(ads.interstitialsShown.length, win ~/ 3, reason: 'win $win');
      }
      expect(ads.interstitialsShown, ['game_end', 'game_end']);
    });

    testWidgets('never comes for players who removed ads', (tester) async {
      usePhoneScreen(tester);
      final services = sudokuServices();
      await services.purchases.buyRemoveAds();
      await pumpWin(tester, services);
      for (var win = 1; win <= 3; win++) {
        await tester.tap(find.text('Win a game'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
      }
      expect(fakeAds(services).interstitialsShown, isEmpty);
    });

    testWidgets('never interrupts a game in progress or a game over', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      // Two wins already this session: the next finished game is the third.
      services
        ..onGameFinished()
        ..onGameFinished();
      await openGame(tester, services);
      await loseGame(tester, services);
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      await loseGame(tester, services);
      await tester.tap(restartButton);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(fakeAds(services).interstitialsShown, isEmpty);
      await closeApp(tester);
    });
  });

  group('privacy choices', () {
    testWidgets('appear in Settings only where they are required', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Restore purchases'), 300);
      expect(find.text('Privacy choices'), findsNothing);

      fakeAds(services).privacyOptionsNeeded = true;
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Privacy choices'), 100);
      await tester.ensureVisible(find.text('Privacy choices'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Privacy choices'));
      await tester.pump();
      expect(fakeAds(services).privacyOptionsShown, 1);
    });
  });
}
