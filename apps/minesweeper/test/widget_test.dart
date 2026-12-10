import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minesweeper/app.dart';
import 'package:minesweeper/branding.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/engine/difficulty.dart';
import 'package:minesweeper/game/game_controller.dart';
import 'package:minesweeper/game/mine_game.dart';
import 'package:minesweeper/screens/win_screen.dart';
import 'package:minesweeper/widgets/hero_sea.dart';
import 'package:minesweeper/widgets/minefield_board.dart';
import 'package:minesweeper/widgets/minefield_view.dart';
import 'package:minesweeper/widgets/naval_art.dart';
import 'package:minesweeper/widgets/naval_chrome.dart';

import 'helpers.dart';

final today = DateTime(2026, 12, 3, 10);

void usePhoneScreen(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Services exactly as a brand-new install has them: nothing saved, and
/// no setting touched.
GameServices freshInstall({AdService? ads}) {
  if (ads == null) {
    return GameServices.inMemory(
      gameId: MineBoardGenerator.gameId,
      ownSettings: true,
      themes: CalmThemes.caribbean,
    );
  }
  final store = MemoryStore();
  return GameServices(
    gameId: MineBoardGenerator.gameId,
    store: store,
    ads: ads,
    purchases: FakePurchaseService(store),
    haptics: RecordingHaptics(),
    ownSettings: true,
    themes: CalmThemes.caribbean,
  );
}

/// A player who has already been through the tutorial.
Future<GameServices> player({AdService? ads}) async {
  final services = freshInstall(ads: ads);
  await services.settings.setTutorialSeen(true);
  return services;
}

FakeAdService fakeAds(GameServices services) => services.ads as FakeAdService;

Finder strip() => find.byKey(const ValueKey('banner-strip'));
final extraLifeButton = find.byKey(const ValueKey('extra-life'));
final tryAgainButton = find.byKey(const ValueKey('restart-puzzle'));
final newGameButton = find.byKey(const ValueKey('new-game'));
final sweepButton = find.byKey(const ValueKey('mode-sweep'));
final buoyButton = find.byKey(const ValueKey('mode-buoy'));
final sonarButton = find.byKey(const ValueKey('action-hint'));

String minesMarked(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('mines-marked'))).data!;

/// Whether the lamp on the Buoy button is lit.
bool buoyLampLit(WidgetTester tester) =>
    tester.widget<NavalButton>(buoyButton).lamp!;
String clock(WidgetTester tester) =>
    tester.widget<ElapsedTimeLabel>(find.byType(ElapsedTimeLabel)).text;
String goalLine(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('goal-line'))).data!;

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Where cell [i] is on screen.
Offset cellOnScreen(WidgetTester tester, int i) {
  final board = tester.widget<MinefieldBoard>(find.byType(MinefieldBoard));
  return tester.getTopLeft(find.byType(MinefieldBoard)) +
      MinefieldBoard.cellCenter(board.controller.game.board, board.cellSize, i);
}

Future<void> tapCell(WidgetTester tester, int i) async {
  await tester.tapAt(cellOnScreen(tester, i));
  await tester.pumpAndSettle();
}

Future<void> holdCell(WidgetTester tester, int i) async {
  await tester.longPressAt(cellOnScreen(tester, i));
  await tester.pumpAndSettle();
}

/// Puts [game] in the "Continue" slot and opens it from the home screen.
Future<void> openSaved(
  WidgetTester tester,
  GameServices services,
  MineGame game,
) async {
  await services.saveSlot('current').save(game.toJson());
  await tester.pumpWidget(MinefieldApp(services: services, clock: () => today));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.textContaining('Continue'));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Continue'));
  await tester.pumpAndSettle();
}

Future<void> startGame(WidgetTester tester, String difficulty) async {
  await tester.ensureVisible(find.text('New game'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('New game'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(difficulty));
  await tester.pumpAndSettle();
}

MineGame savedGame(GameServices services) =>
    GameController.peekSavedGame(services)!;

/// Marks every mine: the quick way to win.
Future<void> markEveryMine(WidgetTester tester, MineGame game) async {
  for (final mine in unmarkedMines(game)) {
    await holdCell(tester, mine);
  }
}

void main() {
  group('a brand-new player', () {
    testWidgets('tutorial, then the ship in the daily minefield; a mine '
        'sinks it and a video repairs it, once', (tester) async {
      usePhoneScreen(tester);
      final semantics = tester.ensureSemantics();
      // Nothing saved and no setting touched, like a fresh install.
      final services = freshInstall();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();

      // The first thing shown is how to play, with the aim of the game.
      expect(find.text('Keep the ship safe'), findsOneWidget);
      expect(find.textContaining('mark it with a buoy'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(services.settings.tutorialSeen, isTrue);
      expect(find.text(gameTitle.toUpperCase()), findsOneWidget);
      expect(find.text('Daily minefield'), findsOneWidget);

      await tester.tap(find.text('Daily minefield'));
      await tester.pumpAndSettle();
      final daily = GameController.peekDailyGame(services, today)!;
      final board = daily.board;
      expect(find.text('DAILY · DEC 3'), findsOneWidget);
      expect(board.mines, MineBoardGenerator.daily(today).mines);

      // The ship is there, in water that is already clear.
      expect(find.semantics.byLabel('Your ship'), findsOne);
      for (final cell in board.ship) {
        expect(daily.revealed[cell], isTrue);
      }
      expect(minesMarked(tester), '0 / ${board.mineCount}');
      expect(goalLine(tester), contains('Mark every mine with a buoy'));
      expect(goalLine(tester), contains('safe from the blast'));
      expect(find.text('Banner ad placeholder'), findsOneWidget);

      // Sweeping safe water is fine.
      final safe = hiddenSafeCells(daily);
      await tapCell(tester, safe.first);
      expect(
        GameController.peekDailyGame(services, today)!.revealed[safe.first],
        isTrue,
      );
      expect(find.text('The ship is lost'), findsNothing);

      // A mine: the whole field goes up and the ship is lost.
      final mines = minesOf(board);
      await tester.tapAt(cellOnScreen(tester, mines[0]));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('The ship is lost'),
        findsNothing,
        reason: 'the explosions play first',
      );
      expect(goalLine(tester), contains('A mine went off'));
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(find.text('Watch a video for an extra life'), findsOneWidget);
      expect(find.text('One extra life per board'), findsOneWidget);
      expect(tryAgainButton, findsOneWidget);
      expect(newGameButton, findsNothing, reason: 'there is one daily a day');
      expect(find.semantics.byLabel('Your ship, lost'), findsOne);
      expect(
        (services.feedback.haptics as RecordingHaptics).played.last,
        FeedbackEvent.explode,
      );

      // Nothing can be played behind the panel.
      await tester.tap(buoyButton, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(GameController.peekDailyGame(services, today)!.isLost, isTrue);

      // The video repairs the ship; the mine that went off gets a buoy.
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(fakeAds(services).rewardedShown, ['extra_life']);
      expect(find.text('The ship is lost'), findsNothing);
      expect(find.semantics.byLabel('Your ship'), findsOne);
      var now = GameController.peekDailyGame(services, today)!;
      expect(now.isLost, isFalse);
      expect(now.flagged[mines[0]], isTrue);
      expect(now.revealed[safe.first], isTrue, reason: 'the same board');
      expect(minesMarked(tester), '1 / ${board.mineCount}');
      expect(find.byKey(const ValueKey('extra-life-badge')), findsOneWidget);

      // And only once: the next mine ends it.
      await tapCell(tester, mines[1]);
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(extraLifeButton, findsNothing);
      expect(find.text('Watch a video for an extra life'), findsNothing);
      expect(
        find.text("You've used this board's extra life. You can try it again."),
        findsOneWidget,
      );

      // Trying again starts the same board over, extra life included.
      await tester.tap(tryAgainButton);
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsNothing);
      now = GameController.peekDailyGame(services, today)!;
      expect(now.board.mines, board.mines);
      expect(now.flagCount, 0);
      expect(now.extraLivesUsed, 0);
      expect(minesMarked(tester), '0 / ${board.mineCount}');
      await closeApp(tester);
      semantics.dispose();
    });

    testWidgets('picks a size and gets the board that was promised', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = freshInstall();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('New game'));
      await tester.pumpAndSettle();
      expect(find.text('Easy'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Hard'), findsOneWidget);
      expect(find.text('9 × 9 sea · 10 mines'), findsOneWidget);
      await tester.tap(find.text('Easy'));
      await tester.pumpAndSettle();

      final game = savedGame(services);
      expect(game.board.columns, 9);
      expect(game.board.rows, 9);
      expect(game.mineCount, 10);
      expect(minesMarked(tester), '0 / 10');
      expect(find.byType(MinefieldBoard), findsOneWidget);
      expect(sweepButton, findsOneWidget);
      expect(buoyButton, findsOneWidget);
      await closeApp(tester);
    });
  });

  group('playing', () {
    testWidgets('hold a tile, or use Buoy mode, to mark a mine', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await openSaved(tester, services, MineGame(ringBoard()));
      final b = ringBoard();

      // A long press drops a buoy without sweeping.
      await holdCell(tester, cellAt(b, 1, 1));
      expect(savedGame(services).flagged[cellAt(b, 1, 1)], isTrue);
      expect(savedGame(services).isLost, isFalse);
      expect(minesMarked(tester), '1 / 7');

      // The visible toggle: in Buoy mode a plain tap does the same.
      expect(buoyLampLit(tester), isFalse);
      await tester.tap(buoyButton);
      await tester.pumpAndSettle();
      expect(buoyLampLit(tester), isTrue);
      expect(goalLine(tester), contains('Buoy mode'));
      await tapCell(tester, cellAt(b, 3, 0));
      expect(savedGame(services).flagged[cellAt(b, 3, 0)], isTrue);
      expect(savedGame(services).isLost, isFalse, reason: 'it is a mine');
      expect(minesMarked(tester), '2 / 7');
      // Tapping the buoy again lifts it.
      await tapCell(tester, cellAt(b, 3, 0));
      expect(minesMarked(tester), '1 / 7');
      await tapCell(tester, cellAt(b, 3, 0));

      // Back to sweeping: the buoys protect their tiles.
      await tester.tap(sweepButton);
      await tester.pumpAndSettle();
      expect(buoyLampLit(tester), isFalse);
      await tapCell(tester, cellAt(b, 1, 1));
      expect(savedGame(services).isLost, isFalse);

      // A number with all its buoys in place sweeps the rest around it.
      await tapCell(tester, cellAt(b, 2, 1));
      final game = savedGame(services);
      expect(game.revealed[cellAt(b, 1, 0)], isTrue);
      expect(game.revealed[cellAt(b, 2, 0)], isTrue);
      await closeApp(tester);
    });

    testWidgets('with a mouse, the right button drops a buoy', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      final mine = minesOf(game.board).first;
      await tester.tapAt(cellOnScreen(tester, mine), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(savedGame(services).flagged[mine], isTrue);
      expect(savedGame(services).isLost, isFalse);
      await tester.tapAt(cellOnScreen(tester, mine), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(savedGame(services).flagged[mine], isFalse);
      await closeApp(tester);
    });

    testWidgets('there are as many buoys as mines, and the game says so', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      final closed = hiddenSafeCells(game);
      for (final cell in closed.take(7)) {
        await holdCell(tester, cell);
      }
      expect(minesMarked(tester), '7 / 7');
      expect(find.byType(WinScreen), findsNothing, reason: 'all seven wrong');
      await holdCell(tester, closed[7]);
      expect(minesMarked(tester), '7 / 7');
      expect(goalLine(tester), 'All 7 buoys are out. Lift one to move it.');
      await closeApp(tester);
    });

    testWidgets('marking every mine wins: waters cleared, ship safe', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await services.stats.recordStart('easy');
      await openSaved(tester, services, game);
      final mines = minesOf(game.board);
      for (final mine in mines.take(6)) {
        await holdCell(tester, mine);
      }
      expect(find.byType(WinScreen), findsNothing);
      expect(minesMarked(tester), '6 / 7');

      await tester.longPressAt(cellOnScreen(tester, mines.last));
      await tester.pump(const Duration(milliseconds: 200));
      // The all-clear sweep plays on the board first.
      expect(find.byType(WinScreen), findsNothing);
      expect(goalLine(tester), 'All clear. The ship is safe.');
      expect(minesMarked(tester), '7 / 7');
      await tester.pumpAndSettle();

      expect(find.byType(WinScreen), findsOneWidget);
      expect(find.text('Waters cleared'), findsOneWidget);
      // The ship fires flares, with a buoy over every mine.
      expect(tester.widget<HeroSea>(find.byType(HeroSea)).victory, isTrue);
      expect(
        find.text('Every mine is marked and the ship is safe.'),
        findsOneWidget,
      );
      expect(find.text('Mines marked'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('New best time'), findsOneWidget);
      expect(find.byType(CalmConfetti), findsOneWidget);
      expect(services.stats.statsFor('easy').won, 1);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text(gameTitle.toUpperCase()), findsOneWidget);
      expect(find.textContaining('Continue'), findsNothing);
      await closeApp(tester);
    });

    testWidgets('clearing all the safe water wins too, and the mines get '
        'their buoys', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      final safe = hiddenSafeCells(game);
      for (final cell in safe.take(safe.length - 1)) {
        await tapCell(tester, cell);
      }
      expect(find.byType(WinScreen), findsNothing);
      expect(minesMarked(tester), '0 / 7');
      await tester.tapAt(cellOnScreen(tester, safe.last));
      await tester.pump(const Duration(milliseconds: 200));
      expect(minesMarked(tester), '7 / 7', reason: 'auto-placed');
      await tester.pumpAndSettle();
      expect(find.text('Waters cleared'), findsOneWidget);

      // "New Easy game" starts a fresh board.
      await tester.tap(find.text('New Easy game'));
      await tester.pumpAndSettle();
      expect(find.byType(MinefieldBoard), findsOneWidget);
      expect(savedGame(services).board.columns, 9);
      await closeApp(tester);
    });

    testWidgets('pause covers the sea and stops play', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      final before = clock(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(clock(tester), isNot(before), reason: 'the clock runs');

      await tester.tap(find.byTooltip('Pause'));
      await tester.pumpAndSettle();
      expect(find.text('Paused'), findsOneWidget);
      final paused = clock(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(clock(tester), paused, reason: 'the clock stopped');
      // The cover takes the taps; the buttons are switched off.
      await tester.tapAt(cellOnScreen(tester, hiddenSafeCells(game).first));
      await tester.tap(buoyButton, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(hiddenSafeCells(savedGame(services)), hasLength(18));
      expect(buoyLampLit(tester), isFalse);

      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      expect(find.text('Paused'), findsNothing);
      await tapCell(tester, hiddenSafeCells(game).first);
      expect(hiddenSafeCells(savedGame(services)), hasLength(17));
      await closeApp(tester);
    });

    testWidgets('a game in progress is saved and can be continued', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      final b = game.board;
      await tapCell(tester, cellAt(b, 0, 0));
      await holdCell(tester, cellAt(b, 1, 1));
      await tester.pump(const Duration(seconds: 4));
      final time = clock(tester);
      expect(time, isNot('0:00'));

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Continue  ·  Easy  $time'), findsOneWidget);
      final saved = savedGame(services);
      expect(formatDuration(saved.elapsedSeconds), time);

      await tester.tap(find.textContaining('Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(minesMarked(tester), '1 / 7');
      expect(clock(tester), time, reason: 'picks up where it stopped');
      expect(saved.revealed[cellAt(b, 0, 0)], isTrue);
      expect(saved.flagged[cellAt(b, 1, 1)], isTrue);
      await closeApp(tester);
    });

    testWidgets('a lost game is still lost when it is opened again', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      await tapCell(tester, minesOf(game.board).first);
      expect(find.text('The ship is lost'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(extraLifeButton, findsOneWidget);
      expect(newGameButton, findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('a sonar scan clears one safe tile: free scans first, then '
        'a video', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);

      expect(find.text('AD'), findsOneWidget);
      await tester.tap(sonarButton);
      await tester.pumpAndSettle();
      expect(fakeAds(services).rewardedShown, ['hint']);
      expect(savedGame(services).hintsUsed, 1);
      expect(hiddenSafeCells(savedGame(services)), hasLength(17));
      expect(savedGame(services).isLost, isFalse);

      // A video closed early gives nothing, and says so.
      fakeAds(services).nextRewardedResult = RewardedAdResult.dismissed;
      await tester.tap(sonarButton);
      await tester.pumpAndSettle();
      expect(savedGame(services).hintsUsed, 1);
      expect(find.textContaining('No sonar scan this time'), findsOneWidget);
      await closeApp(tester);
    });
  });

  group('for players who asked their phone for less motion', () {
    void reduceMotion(WidgetTester tester) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }

    testWidgets('a mine ends the game without the shaking and flashing', (
      tester,
    ) async {
      usePhoneScreen(tester);
      reduceMotion(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      final board = tester.getRect(find.byType(MinefieldBoard));

      await tester.tapAt(cellOnScreen(tester, minesOf(game.board).first));
      // No two-and-a-half seconds of explosions: the panel is there on the
      // next frames, and the sea never moved.
      await tester.pump();
      expect(tester.getRect(find.byType(MinefieldBoard)), board);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(tester.getRect(find.byType(MinefieldBoard)), board);

      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(savedGame(services).isLost, isFalse);
      await closeApp(tester);
    });

    testWidgets('a win goes straight to the results', (tester) async {
      usePhoneScreen(tester);
      reduceMotion(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      await markEveryMine(tester, game);
      await tester.pumpAndSettle();
      expect(find.text('Waters cleared'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets(
      'Reduce motion in Settings does the same as the phone setting',
      (tester) async {
        usePhoneScreen(tester);
        final services = await player();
        final game = MineGame(ringBoard());
        await openSaved(tester, services, game);

        // Switch it on from the game's own settings button.
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Reduce motion'), 200);
        expect(services.settings.reduceMotion, isFalse, reason: 'starts off');
        await tester.tap(find.text('Reduce motion'));
        await tester.pumpAndSettle();
        expect(services.settings.reduceMotion, isTrue);
        await tester.pageBack();
        await tester.pumpAndSettle();

        final board = tester.getRect(find.byType(MinefieldBoard));
        await tester.tapAt(cellOnScreen(tester, minesOf(game.board).first));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('The ship is lost'), findsOneWidget);
        expect(tester.getRect(find.byType(MinefieldBoard)), board);
        await closeApp(tester);
      },
    );
  });

  group('for screen readers', () {
    /// Where a semantics node is on screen.
    Rect onScreen(WidgetTester tester, String label) {
      final node = find.semantics.byLabel(label).evaluate().single;
      var rect = node.rect;
      for (SemanticsNode? n = node; n != null; n = n.parent) {
        final transform = n.transform;
        if (transform != null) {
          rect = MatrixUtils.transformRect(transform, rect);
        }
      }
      final ratio = tester.view.devicePixelRatio;
      return Rect.fromLTRB(
        rect.left / ratio,
        rect.top / ratio,
        rect.right / ratio,
        rect.bottom / ratio,
      );
    }

    testWidgets('every tile is announced where it is drawn, also after the '
        'game-over panel has come and gone', (tester) async {
      usePhoneScreen(tester);
      final semantics = tester.ensureSemantics();
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      final b = game.board;

      void expectInPlace(int cell, String label) {
        final rect = onScreen(tester, label);
        final center = cellOnScreen(tester, cell);
        expect((rect.center - center).distance, lessThan(1.5), reason: label);
        expect(
          rect.width,
          closeTo(
            tester.getSize(find.byType(MinefieldBoard)).width / b.columns,
            1,
          ),
        );
      }

      expectInPlace(cellAt(b, 0, 0), 'Row 1, column 1: deep water');
      expectInPlace(cellAt(b, 6, 6), 'Row 7, column 7: deep water');
      expectInPlace(cellAt(b, 2, 1), 'Row 3, column 2: 2');
      expect(find.semantics.byLabel('Mines marked: 0 of 7'), findsOne);
      expect(find.semantics.byLabel('Buoy mode, off'), findsOne);

      // Lose, take the extra life, and look again.
      await tapCell(tester, cellAt(b, 1, 1));
      expect(find.text('The ship is lost'), findsOneWidget);
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expectInPlace(cellAt(b, 1, 1), 'Row 2, column 2: buoy');
      expectInPlace(cellAt(b, 0, 0), 'Row 1, column 1: deep water');
      expectInPlace(cellAt(b, 6, 6), 'Row 7, column 7: deep water');
      expect(
        find.semantics.byLabel('Mines marked: 1 of 7. Ship repaired'),
        findsOne,
      );
      await closeApp(tester);
      semantics.dispose();
    });
  });

  group('game over', () {
    testWidgets('a video closed early, or none available, gives no life', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      await tapCell(tester, minesOf(game.board).first);
      expect(find.text('The ship is lost'), findsOneWidget);

      fakeAds(services).nextRewardedResult = RewardedAdResult.dismissed;
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(
        find.text('No extra life this time. The video has to play to the end.'),
        findsOneWidget,
      );
      expect(savedGame(services).isLost, isTrue);
      expect(savedGame(services).extraLivesUsed, 0);

      fakeAds(services).nextRewardedResult = RewardedAdResult.unavailable;
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('No video is available'), findsOneWidget);
      expect(savedGame(services).isLost, isTrue);

      // It can still be earned afterwards.
      fakeAds(services).nextRewardedResult = RewardedAdResult.rewarded;
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsNothing);
      expect(savedGame(services).extraLivesUsed, 1);
      await closeApp(tester);
    });

    testWidgets('shows the wreck where there is room, and every button on '
        'every phone', (tester) async {
      double wreckHeight() =>
          tester.getSize(find.byKey(OverlayPanel.pictureKey)).height;
      Future<void> loseA(String level, Size phone) async {
        usePhoneScreen(tester, size: phone);
        final services = await player();
        await tester.pumpWidget(
          MinefieldApp(services: services, clock: () => today),
        );
        await tester.pumpAndSettle();
        await startGame(tester, level);
        await tapCell(tester, minesOf(savedGame(services).board).first);
        final reason = '$level on $phone';
        expect(find.text('The ship is lost'), findsOneWidget, reason: reason);
        final panel = tester.getRect(find.byType(GameOverPanel));
        for (final button in [extraLifeButton, tryAgainButton, newGameButton]) {
          final rect = tester.getRect(button);
          expect(rect.top, greaterThanOrEqualTo(panel.top), reason: reason);
          expect(rect.bottom, lessThanOrEqualTo(panel.bottom), reason: reason);
        }
        // The panel hides the whole sea and stays clear of the controls.
        final sea = tester.getRect(find.byType(MinefieldBoard));
        expect(panel.top, lessThanOrEqualTo(sea.top), reason: reason);
        expect(panel.bottom, greaterThanOrEqualTo(sea.bottom), reason: reason);
        expect(panel.left, lessThanOrEqualTo(sea.left), reason: reason);
        expect(panel.right, greaterThanOrEqualTo(sea.right), reason: reason);
        expect(panel.left, greaterThanOrEqualTo(0), reason: reason);
        expect(panel.right, lessThanOrEqualTo(phone.width), reason: reason);
        expect(
          panel.bottom,
          lessThanOrEqualTo(tester.getRect(sweepButton).top),
          reason: reason,
        );
      }

      for (final level in ['Easy', 'Medium', 'Hard']) {
        await loseA(level, const Size(390, 844));
        expect(wreckHeight(), greaterThan(40), reason: level);
        final wreck = find.descendant(
          of: find.byType(GameOverPanel),
          matching: find.byType(ShipPicture),
        );
        expect(tester.widget<ShipPicture>(wreck).damage, 1);
        await closeApp(tester);
      }

      // Narrower and shorter phones: the buttons come before the picture.
      // (The test font is wider than the real one, so the text takes
      // more lines here than on a phone.)
      for (final phone in const [Size(375, 667), Size(360, 740)]) {
        await loseA('Easy', phone);
        expect(wreckHeight(), 0, reason: '$phone');
        await closeApp(tester);
      }
    });

    testWidgets('"New game" leaves the wreck for a fresh board', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      await tapCell(tester, minesOf(game.board).first);
      await tester.tap(newGameButton);
      await tester.pumpAndSettle();

      expect(find.text('The ship is lost'), findsNothing);
      final fresh = savedGame(services);
      expect(fresh.isLost, isFalse);
      expect(fresh.board.columns, 9, reason: 'a real Easy board');
      expect(minesMarked(tester), '0 / 10');

      // The lost game did not save itself over the new one on its way out.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(savedGame(services).isLost, isFalse);
      expect(savedGame(services).board.columns, 9);
      await closeApp(tester);
    });

    testWidgets('players who removed ads get the repair without a video', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await services.purchases.buyRemoveAds();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      expect(strip(), findsNothing);
      expect(find.text('AD'), findsNothing, reason: 'sonar scans are free');

      await tapCell(tester, minesOf(game.board).first);
      expect(find.text('Use your extra life'), findsOneWidget);
      expect(find.text('Watch a video for an extra life'), findsNothing);
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(fakeAds(services).rewardedShown, isEmpty);
      expect(savedGame(services).isLost, isFalse);
      await closeApp(tester);
    });

    testWidgets('the web placeholder video plays through', (tester) async {
      usePhoneScreen(tester);
      // The same fake the web build uses: a five-second countdown.
      final services = await player(ads: FakeAdService());
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      await tapCell(tester, minesOf(game.board).first);
      await tester.tap(extraLifeButton);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Video ad placeholder'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Video ad placeholder'), findsNothing);
      expect(find.text('The ship is lost'), findsNothing);
      expect(savedGame(services).extraLivesUsed, 1);
      await closeApp(tester);
    });
  });

  group('the banner', () {
    Map<String, Rect> gameRects(WidgetTester tester) => {
      'sea': tester.getRect(find.byType(MinefieldView)),
      'sweep button': tester.getRect(sweepButton),
      'buoy button': tester.getRect(buoyButton),
      'sonar button': tester.getRect(sonarButton),
      'goal line': tester.getRect(find.byKey(const ValueKey('goal-line'))),
      'back button': tester.getRect(find.byType(BackButton)),
      'pause button': tester.getRect(find.byTooltip('Pause')),
      'mines counter': tester.getRect(
        find.byKey(const ValueKey('mines-marked')),
      ),
    };

    for (final size in const [Size(390, 844), Size(360, 640), Size(320, 568)]) {
      for (final d in Difficulty.values) {
        final name = '${size.width.toInt()}x${size.height.toInt()}, ${d.label}';
        testWidgets('has its own strip, clear of the game ($name)', (
          tester,
        ) async {
          usePhoneScreen(tester, size: size);
          final services = await player();
          await tester.pumpWidget(
            MinefieldApp(services: services, clock: () => today),
          );
          await tester.pumpAndSettle();
          await startGame(tester, d.label);

          expect(find.text('Banner ad placeholder'), findsOneWidget);
          final banner = tester.getRect(strip());
          expect(banner.height, greaterThanOrEqualTo(50));
          expect(banner.height, lessThanOrEqualTo(60), reason: 'small');
          expect(banner.width, size.width, reason: 'a full-width strip');

          final rects = gameRects(tester);
          rects.forEach((name, rect) {
            expect(
              banner.overlaps(rect),
              isFalse,
              reason: 'the banner covers the $name',
            );
            expect(rect.top, greaterThanOrEqualTo(0));
            expect(rect.bottom, lessThanOrEqualTo(size.height));
          });
          // Under the title bar, above the sea, far from the buttons.
          expect(
            banner.top,
            greaterThanOrEqualTo(rects['back button']!.bottom),
          );
          expect(banner.bottom, lessThanOrEqualTo(rects['sea']!.top));
          // The sea and the buttons do not overlap each other either.
          expect(
            rects['sea']!.bottom,
            lessThanOrEqualTo(rects['goal line']!.top),
          );
          expect(
            rects['goal line']!.bottom,
            lessThanOrEqualTo(rects['buoy button']!.top),
          );
          await closeApp(tester);
        });
      }
    }

    testWidgets('is only on the game screen, and nothing moves under it', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      expect(strip(), findsNothing, reason: 'not on the home screen');
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(strip(), findsNothing, reason: 'not in settings');
      await tester.pageBack();
      await tester.pumpAndSettle();

      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      final banner = tester.getRect(strip());
      final sea = tester.getRect(find.byType(MinefieldBoard));
      // Pausing, losing and the game-over panel move nothing.
      await tester.tap(find.byTooltip('Pause'));
      await tester.pumpAndSettle();
      expect(tester.getRect(strip()), banner);
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      await tapCell(tester, minesOf(game.board).first);
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(tester.getRect(strip()), banner);
      expect(tester.getRect(find.byType(MinefieldBoard)), sea);
      await closeApp(tester);
    });

    testWidgets('is gone once Remove Ads is owned', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      await openSaved(tester, services, MineGame(ringBoard()));
      expect(strip(), findsOneWidget);
      await services.purchases.buyRemoveAds();
      await tester.pumpAndSettle();
      expect(strip(), findsNothing);
      expect(find.text('Banner ad placeholder'), findsNothing);
      await closeApp(tester);
    });
  });

  group('the full-screen ad', () {
    /// Wins the open game by marking every mine and goes back home.
    Future<void> winAndGoHome(
      WidgetTester tester,
      GameServices services,
    ) async {
      await markEveryMine(tester, savedGame(services));
      await tester.pumpAndSettle();
      expect(find.byType(WinScreen), findsOneWidget);
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
    }

    testWidgets('comes after every third finished game, won or lost, and '
        'never during one', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();

      // 1: a win.
      await startGame(tester, 'Easy');
      await winAndGoHome(tester, services);
      expect(fakeAds(services).interstitialsShown, isEmpty);

      // 2: a loss, then "Try again".
      await startGame(tester, 'Easy');
      await tapCell(tester, minesOf(savedGame(services).board).first);
      expect(find.text('The ship is lost'), findsOneWidget);
      await tester.tap(tryAgainButton);
      await tester.pumpAndSettle();
      expect(fakeAds(services).interstitialsShown, isEmpty);

      // 3: that second attempt is lost too. The ad is due now, but it
      // waits for the player to move on; it never covers the game.
      await tapCell(tester, minesOf(savedGame(services).board).first);
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(fakeAds(services).interstitialsShown, isEmpty);
      await tester.tap(newGameButton);
      await tester.pumpAndSettle();
      expect(fakeAds(services).interstitialsShown, ['game_end']);
      expect(find.byType(MinefieldBoard), findsOneWidget);

      // 4 and 5: no ad. 6: again.
      await winAndGoHome(tester, services);
      await startGame(tester, 'Easy');
      await winAndGoHome(tester, services);
      expect(fakeAds(services).interstitialsShown, hasLength(1));
      await startGame(tester, 'Easy');
      await markEveryMine(tester, savedGame(services));
      await tester.pumpAndSettle();
      expect(fakeAds(services).interstitialsShown, hasLength(1));
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(fakeAds(services).interstitialsShown, hasLength(2));
      await closeApp(tester);
    });

    testWidgets('never comes for players who removed ads', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      await services.purchases.buyRemoveAds();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      for (var k = 0; k < 3; k++) {
        await startGame(tester, 'Easy');
        await winAndGoHome(tester, services);
      }
      expect(fakeAds(services).interstitialsShown, isEmpty);
      await closeApp(tester);
    });
  });

  group('the size of the sea', () {
    testWidgets('on a phone Easy, Medium and Hard are shown whole, with '
        'tappable tiles; Expert and Admiral are seas to move around in', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      for (final d in Difficulty.values) {
        await startGame(tester, d.label);
        if (find.text('Start a new game?').evaluate().isNotEmpty) {
          await tester.tap(find.text('New game').last);
          await tester.pumpAndSettle();
        }
        final board = tester.widget<MinefieldBoard>(
          find.byType(MinefieldBoard),
        );
        if (d.cells > Difficulty.hard.cells) {
          // Far too big to show whole: at a comfortable size, to drag.
          expect(
            find.byKey(const ValueKey('minefield-pan')),
            findsOneWidget,
            reason: d.label,
          );
          expect(board.cellSize, MinefieldView.panCell);
          await tester.pageBack();
          await tester.pumpAndSettle();
          continue;
        }
        expect(
          find.byKey(const ValueKey('minefield-pan')),
          findsNothing,
          reason: '${d.label} needs no dragging on a 390x844 phone',
        );
        expect(
          board.cellSize,
          greaterThanOrEqualTo(MinefieldView.minFitCell),
          reason: d.label,
        );
        final rect = tester.getRect(find.byType(MinefieldBoard));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(390));
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await closeApp(tester);
    });

    testWidgets('on a phone with a notch and a home bar, Hard still fits '
        'whole', (tester) async {
      // An iPhone 14: 390x844 with 47 points taken at the top and 34 at
      // the bottom.
      usePhoneScreen(tester);
      tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
      tester.view.viewPadding = const FakeViewPadding(
        top: 47 * 3,
        bottom: 34 * 3,
      );
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      final services = await player();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      await startGame(tester, 'Hard');
      expect(find.byKey(const ValueKey('minefield-pan')), findsNothing);
      final board = tester.widget<MinefieldBoard>(find.byType(MinefieldBoard));
      expect(board.cellSize, greaterThanOrEqualTo(MinefieldView.minFitCell));
      final sea = tester.getRect(find.byType(MinefieldBoard));
      expect(sea.bottom, lessThanOrEqualTo(tester.getRect(sweepButton).top));
      expect(tester.getRect(sweepButton).bottom, lessThanOrEqualTo(844 - 34));
      await closeApp(tester);
    });

    testWidgets('on a small phone the big sea can be dragged instead of '
        'shrinking', (tester) async {
      usePhoneScreen(tester, size: const Size(320, 568));
      final services = await player();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      await startGame(tester, 'Hard');

      expect(find.byKey(const ValueKey('minefield-pan')), findsOneWidget);
      expect(find.textContaining('Drag to look around'), findsOneWidget);
      final board = tester.widget<MinefieldBoard>(find.byType(MinefieldBoard));
      expect(board.cellSize, MinefieldView.panCell);

      // The ship starts in view, and the tiles around it can be played.
      final game = savedGame(services);
      final view = tester.getRect(find.byType(MinefieldView));
      for (final cell in game.board.ship) {
        expect(view.contains(cellOnScreen(tester, cell)), isTrue);
      }
      final near = hiddenSafeCells(
        game,
      ).firstWhere((i) => view.deflate(20).contains(cellOnScreen(tester, i)));
      await tapCell(tester, near);
      expect(savedGame(services).revealed[near], isTrue);

      // Dragging moves the sea.
      final before = cellOnScreen(tester, game.board.ship.first);
      await tester.dragFrom(view.center, const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(
        cellOnScreen(tester, game.board.ship.first).dy,
        lessThan(before.dy),
      );
      await closeApp(tester);
    });
  });

  group('the daily minefield', () {
    testWidgets('clearing it starts the streak and shows on the home screen', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await player();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();
      expect(find.text('Thursday, Dec 3'), findsOneWidget);

      await tester.tap(find.text('Daily minefield'));
      await tester.pumpAndSettle();
      // Leave and come back: the card shows it is under way.
      await tester.pump(const Duration(seconds: 2));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('In progress · 0:0'), findsOneWidget);

      await tester.tap(find.text('Daily minefield'));
      await tester.pumpAndSettle();
      await markEveryMine(
        tester,
        GameController.peekDailyGame(services, today)!,
      );
      await tester.pumpAndSettle();
      expect(find.text('Daily waters cleared'), findsOneWidget);
      expect(find.text('Day streak'), findsOneWidget);
      expect(find.text('Streak rewards'), findsOneWidget);
      expect(services.streak.currentStreak(today), 1);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Cleared · come back tomorrow'), findsOneWidget);
      expect(find.byType(StreakCounter), findsOneWidget);
      expect(services.stats.statsFor('daily').won, 1);
      await closeApp(tester);
    });
  });

  group('the shared screens', () {
    testWidgets('settings, how to play and statistics', (tester) async {
      usePhoneScreen(tester);
      final services = await player();
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(ThemePicker), findsOneWidget);
      expect(find.text('GAMEPLAY'), findsNothing, reason: 'no own switches');
      expect(find.text('Vibration'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('How to play'), 200);
      await tester.tap(find.text('How to play'));
      await tester.pumpAndSettle();
      expect(find.text('Keep the ship safe'), findsOneWidget);
      for (final title in [
        'Read the sonar',
        'Sweep and mark',
        'One blast sinks the ship',
      ]) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
      }
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Remove ads'), 200);
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('sonar scans and the ship repair'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Statistics'));
      await tester.pumpAndSettle();
      expect(find.text('BY DIFFICULTY'), findsOneWidget);
      for (final d in Difficulty.values) {
        expect(find.text(d.label), findsOneWidget);
      }
      await closeApp(tester);
    });

    testWidgets('larger text still fits', (tester) async {
      for (final size in const [Size(390, 844), Size(320, 568)]) {
        usePhoneScreen(tester, size: size);
        final services = await player();
        await services.settings.setLargerText(true);
        final game = MineGame(ringBoard());
        await openSaved(tester, services, game);
        expect(find.byType(MinefieldBoard), findsOneWidget);
        await tapCell(tester, minesOf(game.board).first);
        expect(find.text('The ship is lost'), findsOneWidget);
        expect(extraLifeButton, findsOneWidget);
        await closeApp(tester);
      }
    });
  });
}
