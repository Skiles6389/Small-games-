// The sea moves on its own (waves, the ship bobbing, the radar turning).
// The other test files switch that off so they can wait for everything to
// come to rest. This file switches it on, and checks when it runs and,
// just as important, when it stops.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minesweeper/app.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/game/mine_game.dart';
import 'package:minesweeper/widgets/hero_sea.dart';
import 'package:minesweeper/widgets/minefield_board.dart';
import 'package:minesweeper/widgets/naval_art.dart';

import 'helpers.dart';

final today = DateTime(2026, 12, 3, 10);

void main() {
  setUp(() => NavalMotion.ambient = true);
  tearDown(() => NavalMotion.ambient = false);

  /// Lets [seconds] go by, a tenth of a second at a time (there is no
  /// waiting for "everything to stop" when the sea never does).
  Future<void> let(WidgetTester tester, double seconds) async {
    for (var k = 0; k < (seconds * 10).round(); k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// True if something on screen is still asking for new pictures.
  bool moving(WidgetTester tester) => tester.binding.hasScheduledFrame;

  Future<GameServices> openGame(
    WidgetTester tester, {
    bool reduceMotion = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final services = GameServices.inMemory(
      gameId: MineBoardGenerator.gameId,
      ownSettings: true,
      themes: CalmThemes.caribbean,
    );
    await services.settings.setTutorialSeen(true);
    await services.settings.setReduceMotion(reduceMotion);
    await services.saveSlot('current').save(MineGame(ringBoard()).toJson());
    await tester.pumpWidget(
      MinefieldApp(services: services, clock: () => today),
    );
    await let(tester, 1);
    await tester.tap(find.textContaining('Continue'));
    await let(tester, 3);
    expect(find.byType(MinefieldBoard), findsOneWidget);
    return services;
  }

  Offset cellOnScreen(WidgetTester tester, int i) {
    final board = tester.widget<MinefieldBoard>(find.byType(MinefieldBoard));
    return tester.getTopLeft(find.byType(MinefieldBoard)) +
        MinefieldBoard.cellCenter(
          board.controller.game.board,
          board.cellSize,
          i,
        );
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the home picture moves, and rests while a game is open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final services = GameServices.inMemory(
      gameId: MineBoardGenerator.gameId,
      ownSettings: true,
      themes: CalmThemes.caribbean,
    );
    await services.settings.setTutorialSeen(true);
    await tester.pumpWidget(
      MinefieldApp(services: services, clock: () => today),
    );
    await let(tester, 1);
    expect(find.byType(HeroSea), findsOneWidget);
    expect(moving(tester), isTrue);

    // Settings on top: the picture underneath has no reason to move.
    await tester.tap(find.byTooltip('Settings'));
    await let(tester, 1.5);
    expect(moving(tester), isFalse);
    await tester.pageBack();
    await let(tester, 1.5);
    expect(moving(tester), isTrue);
    await closeApp(tester);
  });

  testWidgets('the sea moves during play; it rests when paused, when the '
      'ship is lost, and comes back with the repair', (tester) async {
    await openGame(tester);
    expect(moving(tester), isTrue, reason: 'the sea is moving');

    await tester.tap(find.byTooltip('Pause'));
    await let(tester, 1);
    expect(moving(tester), isFalse, reason: 'covered: nothing to move');
    await tester.tap(find.text('Resume'));
    await let(tester, 1);
    expect(moving(tester), isTrue);

    // A mine: the explosions play, then the panel covers the wreck.
    await tester.tapAt(cellOnScreen(tester, minesOf(ringBoard()).first));
    await let(tester, 0.5);
    expect(moving(tester), isTrue, reason: 'the field is going up');
    await let(tester, 3);
    expect(find.text('The ship is lost'), findsOneWidget);
    expect(moving(tester), isFalse, reason: 'covered again');

    await tester.tap(find.byKey(const ValueKey('extra-life')));
    await let(tester, 2);
    expect(find.text('The ship is lost'), findsNothing);
    expect(moving(tester), isTrue, reason: 'back at sea');
    await closeApp(tester);
  });

  testWidgets('the ship bobs as a ready-made picture, not drawn afresh on '
      'every frame', (tester) async {
    await openGame(tester);
    final before = NavalArt.shipsDrawnInFull;
    await let(tester, 3);
    expect(moving(tester), isTrue);
    expect(NavalArt.shipsDrawnInFull, before, reason: 'thirty frames at sea');

    // Through the explosion she is drawn in full only while she breaks
    // up (a few frames), and once more for the picture of the wreck.
    await tester.tapAt(cellOnScreen(tester, minesOf(ringBoard()).first));
    await let(tester, 3);
    expect(find.text('The ship is lost'), findsOneWidget);
    expect(NavalArt.shipsDrawnInFull - before, inInclusiveRange(1, 8));
    await closeApp(tester);
  });

  testWidgets('with Reduce motion on, the sea is still', (tester) async {
    await openGame(tester, reduceMotion: true);
    expect(moving(tester), isFalse);
    // And a mine brings the panel without any shaking or waiting.
    final before = tester.getRect(find.byType(MinefieldBoard));
    await tester.tapAt(cellOnScreen(tester, minesOf(ringBoard()).first));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('The ship is lost'), findsOneWidget);
    expect(tester.getRect(find.byType(MinefieldBoard)), before);
    await let(tester, 1);
    expect(moving(tester), isFalse);
    await closeApp(tester);
  });

  group('SeaClock', () {
    testWidgets('keeps going on a phone that keeps up', (tester) async {
      final clock = SeaClock(const TestVSync());
      addTearDown(clock.dispose);
      clock.run(true);
      var shown = 0;
      clock.time.addListener(() => shown++);
      for (var k = 0; k < 300; k++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(clock.gaveUp, isFalse);
      expect(clock.isRunning, isTrue);
      expect(clock.time.value, closeTo(4.8, 0.2));
      // About thirty pictures a second, not sixty.
      expect(shown, inInclusiveRange(120, 170));
      clock.run(false);
    });

    testWidgets('stops the sea for good on a phone that can not', (
      tester,
    ) async {
      final clock = SeaClock(const TestVSync());
      addTearDown(clock.dispose);
      clock.run(true);
      // A picture every tenth of a second: ten a second.
      for (var k = 0; k < 150; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(clock.gaveUp, isTrue);
      expect(clock.isRunning, isFalse);
      final stoppedAt = clock.time.value;
      expect(stoppedAt, greaterThan(0));
      // Asking again does not restart it.
      clock.run(true);
      await tester.pump(const Duration(seconds: 1));
      expect(clock.isRunning, isFalse);
      expect(clock.time.value, stoppedAt);
    });

    testWidgets('carries on from where it stopped', (tester) async {
      final clock = SeaClock(const TestVSync());
      addTearDown(clock.dispose);
      clock.run(true);
      for (var k = 0; k < 60; k++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      clock.run(false);
      final paused = clock.time.value;
      await tester.pump(const Duration(seconds: 5));
      expect(clock.time.value, paused);
      clock.run(true);
      for (var k = 0; k < 60; k++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(clock.time.value, greaterThan(paused + 0.5));
      expect(clock.time.value, lessThan(paused + 1.5));
      clock.run(false);
    });

    testWidgets('does nothing where the moving sea is switched off', (
      tester,
    ) async {
      NavalMotion.ambient = false;
      final clock = SeaClock(const TestVSync());
      addTearDown(clock.dispose);
      clock.run(true);
      await tester.pump(const Duration(seconds: 1));
      expect(clock.isRunning, isFalse);
      expect(clock.time.value, 0);
    });
  });
}
