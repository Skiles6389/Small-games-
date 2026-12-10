import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minesweeper/app.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/engine/difficulty.dart';
import 'package:minesweeper/game/game_controller.dart';
import 'package:minesweeper/game/mine_game.dart';
import 'package:minesweeper/scenery/scenery_backdrop.dart';
import 'package:minesweeper/screens/navigation.dart';
import 'package:minesweeper/widgets/minefield_board.dart';
import 'package:minesweeper/widgets/minefield_view.dart';
import 'package:minesweeper/widgets/naval_art.dart';
import 'package:minesweeper/widgets/naval_chrome.dart';
import 'package:minesweeper/widgets/sea_window.dart';

import 'helpers.dart';

final today = DateTime(2026, 12, 4, 10);

void useScreen(WidgetTester tester, [Size size = const Size(390, 844)]) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<GameServices> player() async {
  final services = GameServices.inMemory(
    gameId: MineBoardGenerator.gameId,
    ownSettings: true,
    themes: CalmThemes.caribbean,
  );
  await services.settings.setTutorialSeen(true);
  return services;
}

Future<void> openApp(WidgetTester tester, GameServices services) async {
  await tester.pumpWidget(MinefieldApp(services: services, clock: () => today));
  await tester.pumpAndSettle();
}

/// Opens a board that is the same on every run of the tests.
Future<MineGame> openFixed(
  WidgetTester tester,
  GameServices services,
  Difficulty level, {
  int seed = 7,
}) async {
  final game = MineGame(MineBoardGenerator.generate(level, seed: seed));
  await services.saveSlot('current').save(game.toJson());
  await openApp(tester, services);
  await tester.ensureVisible(find.textContaining('Continue'));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Continue'));
  await tester.pumpAndSettle();
  return game;
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

MineGame saved(GameServices services) =>
    GameController.peekSavedGame(services)!;

final pan = find.byKey(const ValueKey('minefield-pan'));
final pinchable = find.byKey(const ValueKey('minefield-zoom'));
final viewButton = find.byKey(const ValueKey('sea-view-button'));
final extraLifeButton = find.byKey(const ValueKey('extra-life'));

/// The pan and zoom of the sea on screen.
SeaWindow windowOf(WidgetTester tester) =>
    tester.state<MinefieldViewState>(find.byType(MinefieldView)).window!;

double zoomOf(WidgetTester tester) => windowOf(tester).zoom;

/// What the view button would do, or null if there is no button.
SeaViewAction? viewAction(WidgetTester tester) => viewButton.evaluate().isEmpty
    ? null
    : tester.widget<SeaViewButton>(find.byType(SeaViewButton)).action;

/// The board as it is on screen, zoom and all.
Rect boardOnScreen(WidgetTester tester) =>
    tester.getRect(find.byType(MinefieldBoard));

/// The size of a cell on screen.
double cellOnScreenSize(WidgetTester tester) {
  final board = tester.widget<MinefieldBoard>(find.byType(MinefieldBoard));
  return boardOnScreen(tester).width / board.controller.game.board.columns;
}

/// The middle of cell [i] on screen.
Offset cellOnScreen(WidgetTester tester, int i) {
  final board = tester.widget<MinefieldBoard>(find.byType(MinefieldBoard));
  final sea = board.controller.game.board;
  final cell = cellOnScreenSize(tester);
  return boardOnScreen(tester).topLeft +
      Offset((sea.columnOf(i) + 0.5) * cell, (sea.rowOf(i) + 0.5) * cell);
}

/// The opening the sea is seen through.
Rect viewport(WidgetTester tester) =>
    tester.getRect(pan.evaluate().isNotEmpty ? pan : pinchable);

/// The cells of [cells] that are comfortably inside the view.
List<int> inView(WidgetTester tester, Iterable<int> cells) {
  final view = viewport(tester).deflate(cellOnScreenSize(tester));
  return [
    for (final i in cells)
      if (view.contains(cellOnScreen(tester, i))) i,
  ];
}

int clearCount(MineGame game) => game.revealed.where((open) => open).length;

/// Two fingers, [from] apart at first and [to] apart at the end, about
/// [middle]. They rest for [rest] before they move.
Future<void> pinch(
  WidgetTester tester,
  Offset middle, {
  required double from,
  required double to,
  Duration rest = Duration.zero,
}) async {
  final first = await tester.startGesture(
    middle - Offset(from / 2, 0),
    pointer: 1,
  );
  await tester.pump(const Duration(milliseconds: 20));
  final second = await tester.startGesture(
    middle + Offset(from / 2, 0),
    pointer: 2,
  );
  await tester.pump(rest);
  const steps = 12;
  for (var s = 1; s <= steps; s++) {
    final step = (to - from) / 2 / steps;
    await first.moveBy(Offset(-step, 0));
    await second.moveBy(Offset(step, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await first.up();
  await second.up();
  await tester.pumpAndSettle();
}

void main() {
  group('choosing a size', () {
    testWidgets('the sheet offers five sizes, and Expert opens as a sea to '
        'move around in', (tester) async {
      useScreen(tester);
      final services = await player();
      await openApp(tester, services);
      await tester.tap(find.text('New game'));
      await tester.pumpAndSettle();
      for (final d in Difficulty.values) {
        expect(find.text(d.label), findsOneWidget);
        expect(
          find.text('${d.columns} × ${d.rows} sea · ${d.mines} mines'),
          findsOneWidget,
        );
      }
      expect(find.text('17 × 29 sea · 99 mines'), findsOneWidget);
      expect(find.text('25 × 39 sea · 200 mines'), findsOneWidget);

      await tester.tap(find.text('Expert'));
      await tester.pumpAndSettle();
      expect(find.text('Charting the minefield…'), findsNothing);
      expect(pan, findsOneWidget);
      final game = saved(services);
      expect(game.board.difficulty, Difficulty.expert);
      expect(game.board.mineCount, 99);
      expect(game.board.noGuess, isTrue);
      expect(find.text('0 / 99'), findsOneWidget);
      expect(services.stats.statsFor('expert').played, 1);
      await closeApp(tester);
    });

    testWidgets('the statistics have a row for each size', (tester) async {
      useScreen(tester);
      final services = await player();
      await services.stats.recordStart('admiral');
      await services.stats.recordWin('admiral', 1234);
      await openApp(tester, services);
      await tester.tap(find.byTooltip('Statistics'));
      await tester.pumpAndSettle();
      for (final d in Difficulty.values) {
        await tester.scrollUntilVisible(find.text(d.label), 80);
        expect(find.text(d.label), findsOneWidget);
      }
      expect(find.textContaining(formatDuration(1234)), findsWidgets);
      await closeApp(tester);
    });

    testWidgets('a win offers another game of the same size', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.expert);
      // Every mine but one already marked: the last buoy wins it.
      final mines = minesOf(game.board);
      final controller = tester
          .widget<MinefieldBoard>(find.byType(MinefieldBoard))
          .controller;
      for (final mine in mines) {
        controller.longPress(mine);
      }
      await tester.pumpAndSettle();
      expect(find.text('Waters cleared'), findsOneWidget);
      expect(find.text('New Expert game'), findsOneWidget);
      expect(services.stats.statsFor('expert').won, 1);
      await closeApp(tester);
    });
  });

  group('a sea to move around in', () {
    for (final level in [Difficulty.expert, Difficulty.admiral]) {
      testWidgets('${level.label} opens at a comfortable size with the ship '
          'in the middle', (tester) async {
        useScreen(tester);
        final services = await player();
        final game = await openFixed(tester, services, level);
        expect(pan, findsOneWidget);
        expect(zoomOf(tester), 1);
        expect(cellOnScreenSize(tester), closeTo(MinefieldView.panCell, 0.01));
        final view = viewport(tester);
        final ship = cellOnScreen(tester, game.board.ship[1]);
        expect((ship - view.center).distance, lessThan(1));
        // Far more sea than fits: it reaches past the view on every side.
        final sea = boardOnScreen(tester);
        expect(sea.left, lessThan(view.left));
        expect(sea.right, greaterThan(view.right));
        expect(sea.top, lessThan(view.top));
        expect(sea.bottom, greaterThan(view.bottom));
        expect(find.textContaining('Drag to look around'), findsOneWidget);
        expect(viewAction(tester), SeaViewAction.showWhole);
        await closeApp(tester);
      });
    }

    testWidgets('a tap sweeps, a hold drops a buoy, and a drag only moves '
        'the sea', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.admiral);

      // A drag, started on deep water: the sea moves, nothing else.
      final before = boardOnScreen(tester);
      final start = cellOnScreen(
        tester,
        inView(tester, hiddenSafeCells(game)).first,
      );
      await tester.timedDragFrom(
        start,
        const Offset(-90, -60),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      final after = boardOnScreen(tester);
      expect(after.left, lessThan(before.left - 60));
      expect(after.top, lessThan(before.top - 30));
      expect(after.size, before.size, reason: 'moved, not zoomed');
      var now = saved(services);
      expect(clearCount(now), clearCount(game), reason: 'nothing swept');
      expect(now.flagCount, 0, reason: 'nothing marked');
      expect(find.textContaining('Drag to look around'), findsNothing);

      // A tap sweeps exactly the cell under the finger, wherever the sea
      // has been dragged to.
      final safe = inView(tester, hiddenSafeCells(now)).first;
      await tester.tapAt(cellOnScreen(tester, safe));
      await tester.pumpAndSettle();
      now = saved(services);
      expect(now.revealed[safe], isTrue);
      expect(now.isLost, isFalse);

      // A hold marks exactly the cell under the finger.
      final mine = inView(tester, unmarkedMines(now)).first;
      await tester.longPressAt(cellOnScreen(tester, mine));
      await tester.pumpAndSettle();
      now = saved(services);
      expect(now.flagged[mine], isTrue);
      expect(now.flagCount, 1);
      expect(find.text('1 / 200'), findsOneWidget);

      // A finger that wobbles a little is still a tap, not a drag.
      final next = inView(tester, hiddenSafeCells(now)).first;
      final place = boardOnScreen(tester);
      final wobble = await tester.startGesture(cellOnScreen(tester, next));
      await wobble.moveBy(const Offset(4, 3));
      await tester.pump(const Duration(milliseconds: 60));
      await wobble.up();
      await tester.pumpAndSettle();
      expect(saved(services).revealed[next], isTrue);
      expect(boardOnScreen(tester), place, reason: 'the sea stayed put');
      await closeApp(tester);
    });

    testWidgets('a pinch zooms, and never sweeps or marks, however slowly '
        'it starts', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.expert);
      final middle = viewport(tester).center;

      // Out.
      await pinch(tester, middle, from: 220, to: 90);
      expect(zoomOf(tester), lessThan(0.6));
      final out = zoomOf(tester);
      // In again, with both fingers resting first for longer than a hold
      // takes.
      await pinch(
        tester,
        middle,
        from: 80,
        to: 260,
        rest: const Duration(milliseconds: 600),
      );
      expect(zoomOf(tester), greaterThan(out * 2));
      expect(zoomOf(tester), lessThanOrEqualTo(MinefieldView.maxZoom + 0.001));
      // Two fingers put down and lifted again without moving.
      final first = await tester.startGesture(
        middle - const Offset(60, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        middle + const Offset(60, 20),
        pointer: 2,
      );
      await tester.pump(const Duration(milliseconds: 80));
      await first.up();
      await second.up();
      await tester.pumpAndSettle();
      // And held.
      final third = await tester.startGesture(
        middle - const Offset(60, 0),
        pointer: 3,
      );
      final fourth = await tester.startGesture(
        middle + const Offset(60, 20),
        pointer: 4,
      );
      await tester.pump(const Duration(milliseconds: 700));
      await third.up();
      await fourth.up();
      await tester.pumpAndSettle();

      final now = saved(services);
      expect(clearCount(now), clearCount(game), reason: 'nothing swept');
      expect(now.flagCount, 0, reason: 'nothing marked');
      expect(now.isLost, isFalse);

      // A single finger works as before afterwards.
      final safe = inView(tester, hiddenSafeCells(now)).first;
      await tester.tapAt(cellOnScreen(tester, safe));
      await tester.pumpAndSettle();
      expect(saved(services).revealed[safe], isTrue);
      await closeApp(tester);
    });

    testWidgets('the view button shows the whole sea, then goes back to '
        'the ship', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.admiral);
      final view = viewport(tester);

      expect(find.bySemanticsLabel('Show the whole sea'), findsOneWidget);
      await tester.tap(viewButton);
      await tester.pumpAndSettle();
      // All of the sea is in view, and the islands' shore round it.
      final sea = boardOnScreen(tester);
      expect(view.left, lessThanOrEqualTo(sea.left));
      expect(view.top, lessThanOrEqualTo(sea.top));
      expect(view.right, greaterThanOrEqualTo(sea.right));
      expect(view.bottom, greaterThanOrEqualTo(sea.bottom));
      expect((sea.center - view.center).distance, lessThan(1.5));
      expect(cellOnScreenSize(tester), greaterThan(10));
      expect(cellOnScreenSize(tester), lessThan(MinefieldBoard.minTapCell));
      expect(viewAction(tester), SeaViewAction.backToShip);
      expect(find.bySemanticsLabel('Back to the ship'), findsOneWidget);
      expect(find.text('Tap the sea to zoom in'), findsOneWidget);

      await tester.tap(viewButton);
      await tester.pumpAndSettle();
      expect(zoomOf(tester), closeTo(1, 0.001));
      final ship = cellOnScreen(tester, game.board.ship[1]);
      expect((ship - view.center).distance, lessThan(1));
      expect(viewAction(tester), SeaViewAction.showWhole);

      // From anywhere else, the button first shows the whole sea.
      await tester.timedDragFrom(
        view.center,
        const Offset(-150, -200),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(viewAction(tester), SeaViewAction.showWhole);

      // It can not be pressed under the pause panel.
      await tester.tap(find.byTooltip('Pause'));
      await tester.pumpAndSettle();
      final zoom = zoomOf(tester);
      await tester.tap(viewButton, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(zoomOf(tester), zoom);
      await closeApp(tester);
    });

    testWidgets('zoomed out too far to hit a cell, a finger zooms in where '
        'it taps; a mouse still sweeps', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.admiral);
      await tester.tap(viewButton);
      await tester.pumpAndSettle();
      expect(cellOnScreenSize(tester), lessThan(MinefieldBoard.minTapCell));

      // A finger on a mine, of all places: nothing goes off.
      final mine = minesOf(game.board).first;
      await tester.tapAt(cellOnScreen(tester, mine));
      await tester.pumpAndSettle();
      var now = saved(services);
      expect(now.isLost, isFalse);
      expect(clearCount(now), clearCount(game));
      // The view went there instead, at a size that can be tapped.
      expect(zoomOf(tester), closeTo(1, 0.001));
      expect(viewport(tester).contains(cellOnScreen(tester, mine)), isTrue);

      // Nor does a hold mark anything from that far out.
      await tester.tap(viewButton);
      await tester.pumpAndSettle();
      await tester.longPressAt(cellOnScreen(tester, mine));
      await tester.pumpAndSettle();
      expect(saved(services).flagCount, 0);

      // A mouse can point at a small cell, and sweeps it.
      final safe = hiddenSafeCells(now).first;
      expect(
        cellOnScreenSize(tester),
        greaterThanOrEqualTo(MinefieldBoard.minClickCell),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.down(cellOnScreen(tester, safe));
      await mouse.up();
      await tester.pumpAndSettle();
      now = saved(services);
      expect(now.revealed[safe], isTrue);
      expect(find.text('Tap the sea to zoom in'), findsNothing);
      await closeApp(tester);
    });

    testWidgets('a sonar scan that clears water out of view takes the view '
        'there', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.admiral);
      // Off to a far corner.
      for (var k = 0; k < 6; k++) {
        await tester.timedDragFrom(
          viewport(tester).center,
          const Offset(-170, -250),
          const Duration(milliseconds: 200),
        );
        await tester.pumpAndSettle();
      }
      final target = game.hintTarget()!;
      expect(viewport(tester).contains(cellOnScreen(tester, target)), isFalse);
      await tester.tap(find.byKey(const ValueKey('action-hint')));
      await tester.pumpAndSettle();
      expect(saved(services).revealed[target], isTrue);
      expect(viewport(tester).contains(cellOnScreen(tester, target)), isTrue);
      await closeApp(tester);
    });

    const screens = {
      'an ordinary phone': Size(390, 844),
      'a small phone': Size(320, 568),
      'a big phone': Size(430, 932),
      'a phone on its side': Size(844, 390),
      'a tablet': Size(820, 1180),
      'a desktop window': Size(1280, 800),
    };
    for (final MapEntry(key: name, value: size) in screens.entries) {
      testWidgets('on $name Admiral can be seen whole and played close up', (
        tester,
      ) async {
        useScreen(tester, size);
        final services = await player();
        final game = await openFixed(tester, services, Difficulty.admiral);
        expect(tester.takeException(), isNull);
        expect(pan, findsOneWidget);
        final screen = Offset.zero & size;
        final view = viewport(tester);
        // The button is on screen, under the sea, clear of the controls.
        final button = tester.getRect(viewButton);
        expect(screen.contains(button.topLeft), isTrue);
        expect(screen.contains(button.bottomRight), isTrue);
        expect(button.top, greaterThanOrEqualTo(view.bottom));
        expect(
          button.bottom,
          lessThanOrEqualTo(
            tester.getRect(find.byKey(const ValueKey('mode-sweep'))).top,
          ),
        );
        expect(
          button.overlaps(
            tester.getRect(find.byKey(const ValueKey('goal-line'))),
          ),
          isFalse,
        );

        await tester.tap(viewButton);
        await tester.pumpAndSettle();
        final sea = boardOnScreen(tester);
        expect(view.left, lessThanOrEqualTo(sea.left + 0.5));
        expect(view.top, lessThanOrEqualTo(sea.top + 0.5));
        expect(view.right, greaterThanOrEqualTo(sea.right - 0.5));
        expect(view.bottom, greaterThanOrEqualTo(sea.bottom - 0.5));

        await tester.tap(viewButton);
        await tester.pumpAndSettle();
        expect(zoomOf(tester), closeTo(1, 0.001));
        final safe = inView(tester, hiddenSafeCells(game)).first;
        await tester.tapAt(cellOnScreen(tester, safe));
        await tester.pumpAndSettle();
        expect(saved(services).revealed[safe], isTrue);
        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });
    }
  });

  group('the explosion on a big sea', () {
    testWidgets('the whole field is shown going up, then the panel; an '
        'extra life goes back to where the player was', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.admiral);
      // Somewhere away from the ship.
      await tester.timedDragFrom(
        viewport(tester).center,
        const Offset(-140, -180),
        const Duration(milliseconds: 250),
      );
      await tester.pumpAndSettle();
      final before = boardOnScreen(tester);
      final mine = inView(tester, minesOf(game.board)).first;

      await tester.tapAt(cellOnScreen(tester, mine));
      await tester.pump();
      expect(saved(services).isLost, isTrue);
      // The view glides out while the chain runs.
      await tester.pump(const Duration(milliseconds: 250));
      expect(zoomOf(tester), lessThan(1));
      expect(find.text('The ship is lost'), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
      final view = viewport(tester);
      final sea = boardOnScreen(tester);
      expect(view.left, lessThanOrEqualTo(sea.left + 12), reason: 'shaking');
      expect(view.right, greaterThanOrEqualTo(sea.right - 12));
      expect(view.top, lessThanOrEqualTo(sea.top + 12));
      expect(view.bottom, greaterThanOrEqualTo(sea.bottom - 12));
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(find.text('0 / 200'), findsOneWidget);

      // The video repairs the ship: back where the player was, the mine
      // marked, and the game goes on.
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsNothing);
      expect(boardOnScreen(tester).topLeft.dx, closeTo(before.left, 0.5));
      expect(boardOnScreen(tester).topLeft.dy, closeTo(before.top, 0.5));
      expect(zoomOf(tester), closeTo(1, 0.001));
      var now = saved(services);
      expect(now.isLost, isFalse);
      expect(now.flagged[mine], isTrue);
      expect(find.text('1 / 200'), findsOneWidget);
      final safe = inView(tester, hiddenSafeCells(now)).first;
      await tester.tapAt(cellOnScreen(tester, safe));
      await tester.pumpAndSettle();
      expect(saved(services).revealed[safe], isTrue);

      // The second mine ends it; "Try again" starts over at the ship.
      final second = inView(tester, unmarkedMines(saved(services))).first;
      await tester.tapAt(cellOnScreen(tester, second));
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(extraLifeButton, findsNothing);
      await tester.tap(find.byKey(const ValueKey('restart-puzzle')));
      await tester.pumpAndSettle();
      now = saved(services);
      expect(now.isLost, isFalse);
      expect(now.flagCount, 0);
      expect(zoomOf(tester), closeTo(1, 0.001));
      final ship = cellOnScreen(tester, game.board.ship[1]);
      expect((ship - viewport(tester).center).distance, lessThan(1));
      await closeApp(tester);
    });

    /// Hits a mine and counts the explosions drawn in full in each frame
    /// of the blast. Returns the most in one frame.
    Future<int> mostInOneFrame(WidgetTester tester, MineGame game) async {
      final mine = inView(tester, minesOf(game.board)).first;
      await tester.tapAt(cellOnScreen(tester, mine));
      await tester.pump();
      var most = 0;
      for (var frame = 0; frame < 130; frame++) {
        final before = NavalArt.blastsPaintedInFull;
        await tester.pump(const Duration(milliseconds: 16));
        final drawn = NavalArt.blastsPaintedInFull - before;
        if (drawn > most) most = drawn;
      }
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsOneWidget);
      return most;
    }

    testWidgets('two hundred mines are not two hundred explosions to draw: '
        'far off, they come from ready-made pictures', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.admiral);
      // Only the ship's own three blasts are drawn one by one, and the
      // few mines that go off before the view has zoomed out.
      final most = await mostInOneFrame(tester, game);
      expect(most, lessThanOrEqualTo(MinefieldBoard.fullBlasts));
      await closeApp(tester);
    });

    testWidgets('close up, no more than ${MinefieldBoard.fullBlasts} at a '
        'time are drawn in full', (tester) async {
      // On a tablet the whole of an Expert sea fits with cells big enough
      // to see every explosion: ninety-nine mines in view.
      useScreen(tester, const Size(820, 1180));
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.expert);
      expect(
        cellOnScreenSize(tester),
        greaterThan(MinefieldBoard.liveBuoyCell),
      );
      final most = await mostInOneFrame(tester, game);
      // (The ship's three come on top, but late: after the mines.)
      expect(most, lessThanOrEqualTo(MinefieldBoard.fullBlasts + 3));
      expect(most, greaterThan(40), reason: 'the limit was needed');
      await closeApp(tester);
    });

    testWidgets('with Reduce motion nothing moves: the view stays and the '
        'panel comes at once', (tester) async {
      useScreen(tester);
      final services = await player();
      await services.settings.setReduceMotion(true);
      final game = await openFixed(tester, services, Difficulty.admiral);
      final before = boardOnScreen(tester);
      final mine = inView(tester, minesOf(game.board)).first;
      await tester.tapAt(cellOnScreen(tester, mine));
      await tester.pump();
      await tester.pump();
      expect(find.text('The ship is lost'), findsOneWidget);
      expect(boardOnScreen(tester), before);
      // The view button jumps instead of gliding.
      await tester.tap(extraLifeButton);
      await tester.pumpAndSettle();
      await tester.tap(viewButton);
      await tester.pump();
      await tester.pump();
      expect(cellOnScreenSize(tester), lessThan(MinefieldBoard.minTapCell));
      await closeApp(tester);
    });
  });

  group('keeping a big sea quick', () {
    setUp(() => NavalMotion.ambient = true);
    tearDown(() => NavalMotion.ambient = false);

    testWidgets('the picture of the sea is kept while the waves move and '
        'while the sea is dragged about', (tester) async {
      useScreen(tester);
      final services = await player();
      await openFixed(tester, services, Difficulty.admiral);
      await tester.pump(const Duration(seconds: 1));
      final made = MinefieldBoard.seaPictures;

      // Four seconds of moving sea (and of the clock ticking).
      for (var frame = 0; frame < 240; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(MinefieldBoard.seaPictures, made);

      // A long drag, sixty frames of it, and back again.
      for (final by in const [Offset(-360, -540), Offset(360, 540)]) {
        final gesture = await tester.startGesture(viewport(tester).center);
        for (var step = 0; step < 60; step++) {
          await gesture.moveBy(by / 60);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await tester.pump(const Duration(seconds: 1));
      }
      expect(MinefieldBoard.seaPictures, made);
      await closeApp(tester);
    });

    testWidgets('a sweep makes the picture once, not once a frame, and a '
        'buoy not at all', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.admiral);
      await tester.pump(const Duration(seconds: 1));
      var made = MinefieldBoard.seaPictures;

      final safe = inView(tester, hiddenSafeCells(game)).first;
      await tester.tapAt(cellOnScreen(tester, safe));
      // The water takes half a second to open: some thirty frames. It is
      // drawn on top of the picture meanwhile.
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(saved(services).revealed[safe], isTrue);
      expect(MinefieldBoard.seaPictures, made, reason: 'still opening');
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(MinefieldBoard.seaPictures - made, 1);

      made = MinefieldBoard.seaPictures;
      final mine = inView(tester, minesOf(game.board)).first;
      await tester.longPressAt(cellOnScreen(tester, mine));
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(saved(services).flagged[mine], isTrue);
      expect(MinefieldBoard.seaPictures, made);
      await closeApp(tester);
    });

    testWidgets('zooming makes the picture again once the view rests, not '
        'for every frame of the pinch', (tester) async {
      useScreen(tester);
      final services = await player();
      await openFixed(tester, services, Difficulty.expert);
      await tester.pump(const Duration(seconds: 1));
      var made = MinefieldBoard.seaPictures;
      // Out to the whole sea: a much smaller picture will do.
      await tester.tap(viewButton);
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(MinefieldBoard.seaPictures - made, 1);
      made = MinefieldBoard.seaPictures;
      // And back to life size: a sharper one again.
      await tester.tap(viewButton);
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(MinefieldBoard.seaPictures - made, 1);
      await closeApp(tester);
    });

    testWidgets('a sea that is shown whole is one picture, made again only '
        'when its water changes', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.medium);
      await tester.pump(const Duration(seconds: 1));
      var made = MinefieldBoard.seaPictures;
      for (var frame = 0; frame < 120; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(MinefieldBoard.seaPictures, made);
      final safe = hiddenSafeCells(game).first;
      await tester.tapAt(cellOnScreen(tester, safe));
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(MinefieldBoard.seaPictures - made, 1);
      made = MinefieldBoard.seaPictures;
      // Buoy mode turns the frame buoy-colored: that is in the picture.
      await tester.tap(find.byKey(const ValueKey('mode-buoy')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(MinefieldBoard.seaPictures - made, 1);
      await closeApp(tester);
    });

    testWidgets('the picture never has more pixels than its budget, close '
        'up or far out', (tester) async {
      useScreen(tester);
      final services = await player();
      await openFixed(tester, services, Difficulty.admiral);
      // Nothing to assert on directly: making a picture past the budget
      // would show as a failed image. Zoom all the way in and out.
      await pinch(tester, viewport(tester).center, from: 80, to: 300);
      expect(zoomOf(tester), closeTo(MinefieldView.maxZoom, 0.01));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(viewButton);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('Hard on a phone', () {
    testWidgets('is shown whole as before, and can be pinched larger and '
        'put back', (tester) async {
      useScreen(tester);
      final services = await player();
      final game = await openFixed(tester, services, Difficulty.hard);
      expect(pan, findsNothing);
      expect(pinchable, findsOneWidget);
      final whole = boardOnScreen(tester);
      expect(whole.width, closeTo(366, 0.01));
      expect(viewButton, findsNothing, reason: 'nothing to put back yet');

      // A drag does nothing while it is whole.
      await tester.timedDragFrom(
        whole.center,
        const Offset(-80, -60),
        const Duration(milliseconds: 250),
      );
      await tester.pumpAndSettle();
      expect(boardOnScreen(tester), rectMoreOrLessEquals(whole, epsilon: 0.01));

      await pinch(tester, whole.center, from: 90, to: 300);
      expect(zoomOf(tester), greaterThan(1.4));
      expect(cellOnScreenSize(tester), greaterThan(40));
      // Still inside its own frame.
      expect(viewport(tester), rectMoreOrLessEquals(whole, epsilon: 0.01));
      var now = saved(services);
      expect(clearCount(now), clearCount(game));
      expect(now.flagCount, 0);
      expect(viewAction(tester), SeaViewAction.showWhole);

      // Taps land on the right cell while it is enlarged.
      final safe = inView(tester, hiddenSafeCells(now)).first;
      await tester.tapAt(cellOnScreen(tester, safe));
      await tester.pumpAndSettle();
      now = saved(services);
      expect(now.revealed[safe], isTrue);
      expect(now.isLost, isFalse);

      await tester.tap(viewButton);
      await tester.pumpAndSettle();
      expect(boardOnScreen(tester), rectMoreOrLessEquals(whole, epsilon: 0.01));
      expect(viewButton, findsNothing);
      await closeApp(tester);
    });

    testWidgets('Easy and Medium just sit there', (tester) async {
      useScreen(tester);
      for (final level in [Difficulty.easy, Difficulty.medium]) {
        final services = await player();
        await openFixed(tester, services, level);
        expect(pan, findsNothing);
        expect(pinchable, findsNothing);
        expect(viewButton, findsNothing);
        final whole = boardOnScreen(tester);
        await pinch(tester, whole.center, from: 90, to: 260);
        expect(
          boardOnScreen(tester),
          rectMoreOrLessEquals(whole, epsilon: 0.01),
        );
        await closeApp(tester);
      }
    });
  });

  group('the islands', () {
    for (final level in [Difficulty.expert, Difficulty.admiral]) {
      testWidgets('lie on every side of the ${level.label} sea and never '
          'on it', (tester) async {
        useScreen(tester);
        final services = await player();
        await openFixed(tester, services, level);
        await tester.tap(viewButton);
        await tester.pumpAndSettle();
        final sea = boardOnScreen(tester);
        final view = viewport(tester);
        final zoom = zoomOf(tester);
        // The backdrop inside the view: the one whose edges are not the
        // screen's.
        final scene = tester
            .stateList<SceneryBackdropState>(find.byType(SceneryBackdrop))
            .singleWhere((state) => !state.widget.runsOffEdges);
        final origin = tester.getTopLeft(find.byWidget(scene.widget));
        final islands = [
          for (final islet in scene.plan!.islets)
            Rect.fromLTRB(
              origin.dx + islet.bounds.left * zoom,
              origin.dy + islet.bounds.top * zoom,
              origin.dx + islet.bounds.right * zoom,
              origin.dy + islet.bounds.bottom * zoom,
            ),
        ];
        expect(islands.length, greaterThanOrEqualTo(10));
        for (final island in islands) {
          expect(island.overlaps(sea), isFalse, reason: '$island on the sea');
          expect(view.inflate(1).contains(island.topLeft), isTrue);
          expect(view.inflate(1).contains(island.bottomRight), isTrue);
        }
        expect(islands.where((i) => i.bottom <= sea.top), isNotEmpty);
        expect(islands.where((i) => i.top >= sea.bottom), isNotEmpty);
        expect(islands.where((i) => i.right <= sea.left), isNotEmpty);
        expect(islands.where((i) => i.left >= sea.right), isNotEmpty);
        await closeApp(tester);
      });
    }
  });

  group('"Charting the minefield…"', () {
    Future<void> pumpHome(WidgetTester tester, GameServices services) async {
      await tester.pumpWidget(
        GameServicesScope(
          services: services,
          child: MaterialApp(
            theme: CalmTheme.build(),
            home: const Scaffold(body: Center(child: Text('Home'))),
          ),
        ),
      );
    }

    testWidgets('comes up if a board takes a moment, and goes when it is '
        'there', (tester) async {
      useScreen(tester);
      final services = await player();
      await pumpHome(tester, services);
      final board = Completer<GameController>();
      unawaited(openGame(tester.element(find.text('Home')), board.future));

      // Not at once: most boards are there before anyone could read it.
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Charting the minefield…'), findsNothing);
      await tester.pump(chartingNoticeAfter);
      expect(find.text('Charting the minefield…'), findsOneWidget);
      // Taps do nothing meanwhile.
      await tester.tap(find.text('Home'), warnIfMissed: false);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Charting the minefield…'), findsOneWidget);

      board.complete(
        await GameController.newGame(services, Difficulty.admiral, seed: 3),
      );
      await tester.pumpAndSettle();
      expect(find.text('Charting the minefield…'), findsNothing);
      expect(find.byType(MinefieldBoard), findsOneWidget);
      expect(find.text('0 / 200'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('does not come up when the board is there at once', (
      tester,
    ) async {
      useScreen(tester);
      final services = await player();
      await pumpHome(tester, services);
      unawaited(
        openGame(
          tester.element(find.text('Home')),
          GameController.newGame(services, Difficulty.admiral, seed: 3),
        ),
      );
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.text('Charting the minefield…'), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.byType(MinefieldBoard), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('a board made in steps lets the notice be drawn', (
      tester,
    ) async {
      // The slowest phone imaginable: a stop after every pass.
      final before = MineBoardGenerator.stepBudget;
      addTearDown(() => MineBoardGenerator.stepBudget = before);
      MineBoardGenerator.stepBudget = Duration.zero;
      useScreen(tester);
      final services = await player();
      await pumpHome(tester, services);
      // (A seed that takes several passes.)
      final seed = [for (var s = 1; s < 200; s++) s].firstWhere(
        (s) =>
            MineBoardGenerator.generateWithReport(
              Difficulty.admiral,
              seed: s,
            ).passes >=
            3,
      );
      unawaited(
        openGame(
          tester.element(find.text('Home')),
          GameController.newGame(services, Difficulty.admiral, seed: seed),
        ),
      );
      // Each frame lets one more pass run; the screen is never held up.
      var frames = 0;
      while (find.byType(MinefieldBoard).evaluate().isEmpty && frames < 100) {
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
      }
      expect(frames, greaterThanOrEqualTo(2));
      expect(frames, lessThan(100));
      await tester.pumpAndSettle();
      expect(saved(services).board.noGuess, isTrue);
      await closeApp(tester);
    });
  });
}
