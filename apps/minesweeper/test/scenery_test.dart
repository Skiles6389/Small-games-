import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minesweeper/app.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/engine/difficulty.dart';
import 'package:minesweeper/game/game_controller.dart';
import 'package:minesweeper/game/mine_game.dart';
import 'package:minesweeper/scenery/island_art.dart';
import 'package:minesweeper/scenery/scenery_backdrop.dart';
import 'package:minesweeper/widgets/hero_sea.dart';
import 'package:minesweeper/widgets/minefield_board.dart';
import 'package:minesweeper/widgets/minefield_view.dart';
import 'package:minesweeper/widgets/naval_art.dart';
import 'package:minesweeper/widgets/naval_chrome.dart';

import 'helpers.dart';

final today = DateTime(2026, 12, 3, 10);

void useScreen(
  WidgetTester tester,
  Size size, {
  EdgeInsets notch = EdgeInsets.zero,
}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = FakeViewPadding(
    top: notch.top * 3,
    bottom: notch.bottom * 3,
  );
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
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

Future<void> startGame(WidgetTester tester, String level) async {
  await tester.ensureVisible(find.text('New game'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('New game'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(level));
  await tester.pumpAndSettle();
}

Future<void> openSaved(
  WidgetTester tester,
  GameServices services,
  MineGame game,
) async {
  await services.saveSlot('current').save(game.toJson());
  await openApp(tester, services);
  await tester.ensureVisible(find.textContaining('Continue'));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Continue'));
  await tester.pumpAndSettle();
}

/// Opens a board that is the same on every run of the tests.
Future<void> openFixed(
  WidgetTester tester,
  GameServices services,
  Difficulty level, {
  int seed = 7,
}) => openSaved(
  tester,
  services,
  MineGame(MineBoardGenerator.generate(level, seed: seed)),
);

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Every backdrop on screen, with where on the screen each of its islands
/// is (lagoon and all).
List<(SceneryBackdropState, List<Rect>)> sceneries(WidgetTester tester) => [
  for (final state in tester.stateList<SceneryBackdropState>(
    find.byType(SceneryBackdrop),
  ))
    (
      state,
      [
        for (final islet in state.plan!.islets)
          islet.bounds.shift(state.area.topLeft),
      ],
    ),
];

/// Every island on screen that can actually be seen: inside its own
/// backdrop and inside every viewport that clips it.
List<Rect> islandsOnScreen(WidgetTester tester) => [
  for (final (state, islands) in sceneries(tester))
    for (final island in islands)
      if (island.overlaps(state.area)) island.intersect(state.area),
];

/// Everything on the game screen that has to stay clear, by name.
Map<String, Rect> controls(WidgetTester tester) {
  final pan = find.byKey(const ValueKey('minefield-pan'));
  return {
    'top bar': tester.getRect(find.byType(AppBar)),
    if (find.byKey(const ValueKey('banner-strip')).evaluate().isNotEmpty)
      'ad': tester.getRect(find.byKey(const ValueKey('banner-strip'))),
    'counter': tester.getRect(
      find.ancestor(
        of: find.byKey(const ValueKey('mines-marked')),
        matching: find.byType(HullPlate),
      ),
    ),
    // A board that is dragged about is seen through its window.
    'board': pan.evaluate().isNotEmpty
        ? tester
              .getRect(find.byType(MinefieldBoard))
              .intersect(tester.getRect(pan))
        : tester.getRect(find.byType(MinefieldBoard)),
    'goal': tester.getRect(find.byKey(const ValueKey('goal-line'))),
    for (final key in const ['mode-sweep', 'mode-buoy', 'action-hint'])
      key: tester.getRect(find.byKey(ValueKey(key))),
  };
}

/// Checks the one rule: no island is over the board or a control.
void expectNothingCovered(WidgetTester tester, String where) {
  final pan = find.byKey(const ValueKey('minefield-pan'));
  final window = pan.evaluate().isNotEmpty ? tester.getRect(pan) : null;
  final screen = Offset.zero & tester.view.physicalSize / 3;
  for (final (state, islands) in sceneries(tester)) {
    // Islands round a dragged board are seen only through its window.
    final inner = window != null && !state.widget.runsOffEdges;
    for (final island in islands) {
      final seen = inner
          ? island.intersect(window)
          : island.intersect(state.area).intersect(screen);
      if (seen.width <= 0 || seen.height <= 0) continue;
      controls(tester).forEach((name, rect) {
        // The window itself is what the screen's own islands stay off.
        final clear = name == 'board' && window != null && !inner
            ? window
            : rect;
        expect(
          seen.overlaps(clear),
          isFalse,
          reason: '$where: an island at $seen is over the $name at $clear',
        );
      });
    }
  }
}

const phones = {
  'iPhone 14': Size(390, 844),
  'iPhone 14 in Safari': Size(390, 664),
  'iPhone SE (1st)': Size(320, 568),
  'small Android': Size(360, 640),
  'iPhone Pro Max': Size(430, 932),
  'tablet': Size(820, 1180),
  'phone on its side': Size(844, 390),
  'desktop browser': Size(1280, 800),
  'wide desktop browser': Size(1920, 1000),
};

void main() {
  group('the islands never cover the board or the controls', () {
    for (final MapEntry(key: name, value: size) in phones.entries) {
      for (final level in const [
        'Easy',
        'Medium',
        'Hard',
        'Expert',
        'Admiral',
      ]) {
        testWidgets('$level on $name (${size.width.round()}x'
            '${size.height.round()})', (tester) async {
          useScreen(tester, size);
          final services = await player();
          // (A fixed board, so that a failure can be had again.)
          await openSaved(
            tester,
            services,
            MineGame(
              MineBoardGenerator.generate(
                Difficulty.values.byName(level.toLowerCase()),
                seed: stableHash('$name/$level'),
              ),
            ),
          );
          expect(find.byType(MinefieldBoard), findsOneWidget);
          expectNothingCovered(tester, 'at the start');

          // Every tile can still be tapped: sweep the water next to the
          // open sea and see that the game takes it.
          final before = GameController.peekSavedGame(services)!;
          final board = tester.widget<MinefieldBoard>(
            find.byType(MinefieldBoard),
          );
          final next = hiddenSafeCells(before).firstWhere(
            (i) => before.board.neighbours[i].any((n) => before.revealed[n]),
          );
          final at =
              tester.getTopLeft(find.byType(MinefieldBoard)) +
              MinefieldBoard.cellCenter(before.board, board.cellSize, next);
          if ((Offset.zero & size).contains(at) &&
              (find.byKey(const ValueKey('minefield-pan')).evaluate().isEmpty ||
                  tester
                      .getRect(find.byKey(const ValueKey('minefield-pan')))
                      .deflate(4)
                      .contains(at))) {
            await tester.tapAt(at);
            await tester.pumpAndSettle();
            expect(
              GameController.peekSavedGame(services)!.revealed[next],
              isTrue,
            );
          }

          // Buoy mode, pause and the settings do not move anything under
          // an island either.
          await tester.tap(find.byKey(const ValueKey('mode-buoy')));
          await tester.pumpAndSettle();
          expectNothingCovered(tester, 'in buoy mode');
          await tester.tap(find.byTooltip('Pause'));
          await tester.pumpAndSettle();
          expectNothingCovered(tester, 'paused');
          await closeApp(tester);
        });
      }
    }

    testWidgets('on a phone with a notch and a home bar', (tester) async {
      useScreen(
        tester,
        const Size(390, 844),
        notch: const EdgeInsets.only(top: 47, bottom: 34),
      );
      await openFixed(tester, await player(), Difficulty.easy);
      expectNothingCovered(tester, 'notch');
      expect(islandsOnScreen(tester), isNotEmpty);
      await closeApp(tester);
    });

    testWidgets('with larger text, and without the ad strip', (tester) async {
      useScreen(tester, const Size(390, 844));
      final services = await player();
      await services.settings.setLargerText(true);
      await openFixed(tester, services, Difficulty.medium);
      expectNothingCovered(tester, 'larger text');
      final withAd = sceneries(tester).first.$1.plan!.keepClear;

      // The ad strip folds away: the layout moves, and the islands with
      // it.
      await services.purchases.buyRemoveAds();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('banner-strip')), findsNothing);
      expect(sceneries(tester).first.$1.plan!.keepClear, isNot(withAd));
      expectNothingCovered(tester, 'no ad');
      await closeApp(tester);
    });

    testWidgets('through an explosion, the game-over panel and the repair', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 844));
      final services = await player();
      final game = MineGame(ringBoard());
      await openSaved(tester, services, game);
      expectNothingCovered(tester, 'before');
      final islands = islandsOnScreen(tester);
      expect(islands, isNotEmpty);

      final board = tester.widget<MinefieldBoard>(find.byType(MinefieldBoard));
      await tester.tapAt(
        tester.getTopLeft(find.byType(MinefieldBoard)) +
            MinefieldBoard.cellCenter(
              game.board,
              board.cellSize,
              minesOf(game.board).first,
            ),
      );
      await tester.pumpAndSettle();
      expect(find.text('The ship is lost'), findsOneWidget);
      // The islands have not moved, and the panel's buttons are clear.
      expect(islandsOnScreen(tester), islands);
      expectNothingCovered(tester, 'lost');
      await tester.tap(find.byKey(const ValueKey('extra-life')));
      await tester.pumpAndSettle();
      // (The spanner in the counter makes it a pixel taller. The islands
      // give way by as much, and no more: they are not dealt afresh.)
      final after = islandsOnScreen(tester);
      expect(after, hasLength(islands.length));
      for (final (index, island) in after.indexed) {
        expect((island.center - islands[index].center).distance, lessThan(3));
      }
      expectNothingCovered(tester, 'repaired');
      await closeApp(tester);
    });
  });

  group('where there is room', () {
    testWidgets('an ordinary phone has islands above and below every board '
        'that is shown whole, and Easy has them at the sides too', (
      tester,
    ) async {
      for (final (level, seed) in [
        for (final level in const [
          Difficulty.easy,
          Difficulty.medium,
          Difficulty.hard,
        ])
          for (var seed = 1; seed <= 6; seed++) (level, seed),
      ]) {
        useScreen(tester, const Size(390, 844));
        await openSaved(
          tester,
          await player(),
          MineGame(MineBoardGenerator.generate(level, seed: seed)),
        );
        final board = tester.getRect(find.byType(MinefieldBoard));
        final islands = islandsOnScreen(tester);
        expect(
          islands.where((i) => i.bottom <= board.top),
          isNotEmpty,
          reason: '$level $seed: above',
        );
        expect(
          islands.where((i) => i.top >= board.bottom),
          isNotEmpty,
          reason: '$level $seed: below',
        );
        if (level == Difficulty.easy) {
          expect(
            islands.where(
              (i) => i.right <= board.left || i.left >= board.right,
            ),
            isNotEmpty,
            reason: 'beside the Easy board',
          );
        }
        await closeApp(tester);
      }
    });

    testWidgets('the sea stands back for the islands only where its cells '
        'stay big enough', (tester) async {
      final easy = MineBoardGenerator.generate(Difficulty.easy, seed: 5);
      final medium = MineBoardGenerator.generate(Difficulty.medium, seed: 5);
      final hard = MineBoardGenerator.generate(Difficulty.hard, seed: 5);
      // An ordinary phone: Easy gives up room, Medium and Hard do not.
      const room = Size(366, 540);
      expect(
        MinefieldView.fitCell(easy, room),
        closeTo((366 - 2 * MinefieldView.islandRoom) / 9, 0.01),
      );
      expect(MinefieldView.fitCell(medium, room), closeTo(366 / 11, 0.01));
      expect(MinefieldView.fitCell(hard, room), closeTo(366 / 13, 0.01));
      // The same phone in a browser with its bars showing: Easy still
      // has room on every side.
      expect(
        MinefieldView.fitCell(easy, const Size(366, 384)),
        closeTo((366 - 2 * MinefieldView.islandRoom) / 9, 0.01),
      );
      // A small phone: there is no room to give, and nothing is given up.
      expect(MinefieldView.fitCell(easy, const Size(296, 288)), 32);
      // Never below the comfortable size because of the islands, and
      // never to the point of having to drag a board that used to fit.
      for (final board in [easy, medium, hard]) {
        for (var w = 200.0; w <= 900; w += 37) {
          for (var h = 200.0; h <= 1100; h += 41) {
            final cell = MinefieldView.fitCell(board, Size(w, h));
            final plain = [
              w / board.columns,
              h / board.rows,
            ].reduce((a, b) => a < b ? a : b);
            if (plain < MinefieldView.minFitCell) {
              expect(cell, isNull);
            } else {
              expect(cell, isNotNull);
              expect(cell! <= plain + 1e-9, isTrue);
              expect(
                cell >=
                    [
                          plain,
                          MinefieldView.comfortableCell,
                          MinefieldView.maxCell,
                        ].reduce((a, b) => a < b ? a : b) -
                        1e-9,
                isTrue,
                reason: '$w x $h',
              );
            }
          }
        }
      }
    });

    testWidgets('a board that has to be dragged has islands round it to drag '
        'into view', (tester) async {
      useScreen(tester, const Size(320, 568));
      await openFixed(tester, await player(), Difficulty.hard);
      final pan = find.byKey(const ValueKey('minefield-pan'));
      expect(pan, findsOneWidget);
      final inner = sceneries(tester)
          .firstWhere((s) => !s.$1.widget.runsOffEdges);
      expect(inner.$2.length, greaterThanOrEqualTo(4));
      final sea = tester.getRect(find.byType(MinefieldBoard));
      for (final island in inner.$2) {
        expect(island.overlaps(sea), isFalse);
        expect(
          island.left >= sea.left - MinefieldView.panShore - 0.5 &&
              island.right <= sea.right + MinefieldView.panShore + 0.5,
          isTrue,
        );
      }
      // Drag to the top left corner of the sea: islands come into view,
      // and still none is over a tile.
      await tester.drag(pan, const Offset(600, 600));
      await tester.pumpAndSettle();
      final window = tester.getRect(pan);
      final seen = [
        for (final island in sceneries(
          tester,
        ).firstWhere((s) => !s.$1.widget.runsOffEdges).$2)
          if (island.overlaps(window)) island,
      ];
      expect(seen, isNotEmpty);
      expectNothingCovered(tester, 'dragged');
      await closeApp(tester);
    });

    testWidgets('a wide window has islands on both sides of the game, on '
        'every screen, and none under it', (tester) async {
      useScreen(tester, const Size(1280, 800));
      await openApp(tester, await player());
      const column = Rect.fromLTWH(380, 0, 520, 800);
      List<Rect> around() =>
          sceneries(tester).firstWhere((s) => s.$1.widget.fillsWindow).$2;
      expect(around().where((i) => i.right <= column.left), isNotEmpty);
      expect(around().where((i) => i.left >= column.right), isNotEmpty);
      expect(around().where((i) => i.overlaps(column)), isEmpty);
      final home = around();

      await startGame(tester, 'Medium');
      expect(around(), home, reason: 'the same sea all round, whatever screen');
      // The game's own islands stay inside its column: none is cut off
      // at the column's edge.
      final own = sceneries(tester).firstWhere((s) => !s.$1.widget.fillsWindow);
      for (final island in own.$2) {
        expect(
          island.left >= column.left && island.right <= column.right,
          isTrue,
        );
      }
      await closeApp(tester);

      // A phone has no room at the sides, and nothing is made for it.
      useScreen(tester, const Size(390, 844));
      await openApp(tester, await player());
      expect(find.byType(SceneryBackdrop), findsNothing);
      await closeApp(tester);
    });

    testWidgets('the home and results pictures show the islands too', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 844));
      await openApp(tester, await player());
      expect(
        tester.getSemantics(find.byType(HeroSea)).label,
        contains('islands'),
      );
      await closeApp(tester);
    });
  });

  group('which islands', () {
    Future<String> islandsFor(WidgetTester tester, MineGame game) async {
      useScreen(tester, const Size(390, 844));
      await openSaved(tester, await player(), game);
      final plan = sceneries(tester).first.$1.plan!;
      await closeApp(tester);
      return [
        for (final islet in plan.islets)
          '${islet.center} ${islet.reachX} ${islet.reachY} ${islet.seed} '
              '${islet.feature}',
      ].join('\n');
    }

    testWidgets('are the same every time for the same board, and different '
        'for another', (tester) async {
      MineGame easy(int seed) =>
          MineGame(MineBoardGenerator.generate(Difficulty.easy, seed: seed));
      final first = await islandsFor(tester, easy(11));
      expect(first, isNotEmpty);
      expect(await islandsFor(tester, easy(11)), first);
      expect(await islandsFor(tester, easy(12)), isNot(first));
    });

    testWidgets("today's daily board has the same islands for everyone", (
      tester,
    ) async {
      MineGame daily() => MineGame(MineBoardGenerator.daily(today));
      final one = await islandsFor(tester, daily());
      expect(one, isNotEmpty);
      expect(await islandsFor(tester, daily()), one);
      expect(
        await islandsFor(
          tester,
          MineGame(
            MineBoardGenerator.daily(today.add(const Duration(days: 1))),
          ),
        ),
        isNot(one),
      );
    });
  });

  group('drawing', () {
    setUp(() => NavalMotion.ambient = true);
    tearDown(() => NavalMotion.ambient = false);

    Future<void> let(WidgetTester tester, double seconds) async {
      for (var k = 0; k < (seconds * 10).round(); k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<GameServices> openGame(
      WidgetTester tester, {
      bool reduceMotion = false,
    }) async {
      useScreen(tester, const Size(390, 844));
      final services = await player();
      await services.settings.setReduceMotion(reduceMotion);
      await services.saveSlot('current').save(MineGame(ringBoard()).toJson());
      await tester.pumpWidget(
        MinefieldApp(services: services, clock: () => today),
      );
      await let(tester, 1);
      await tester.tap(find.textContaining('Continue'));
      await let(tester, 3);
      return services;
    }

    testWidgets('the islands are drawn once and kept as a picture while the '
        'surf and the gulls move', (tester) async {
      await openGame(tester);
      final state = sceneries(tester).first.$1;
      expect(state.plan!.gulls, isNotEmpty);
      final before = IslandArt.stillPaintings;
      final gull = state.plan!.gulls.first;
      final started = state.time;
      await let(tester, 4);
      expect(tester.binding.hasScheduledFrame, isTrue);
      expect(state.time, greaterThan(started + 3));
      expect(
        (gull.at(state.time).position - gull.at(started).position).distance,
        greaterThan(1),
      );
      expect(IslandArt.stillPaintings, before, reason: 'forty frames of surf');

      // The clock ticking in the counter, a sweep, buoy mode: still the
      // same picture.
      final game = MineGame(ringBoard());
      final board = tester.widget<MinefieldBoard>(find.byType(MinefieldBoard));
      await tester.tapAt(
        tester.getTopLeft(find.byType(MinefieldBoard)) +
            MinefieldBoard.cellCenter(
              game.board,
              board.cellSize,
              hiddenSafeCells(game).first,
            ),
      );
      await tester.tap(find.byKey(const ValueKey('mode-buoy')));
      await let(tester, 2);
      expect(IslandArt.stillPaintings, before);
      await closeApp(tester);
    });

    testWidgets('with Reduce motion nothing moves, and the islands are '
        'still there', (tester) async {
      await openGame(tester, reduceMotion: true);
      final state = sceneries(tester).first.$1;
      expect(state.plan!.islets, isNotEmpty);
      expect(state.time, 0);
      await let(tester, 2);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(state.time, 0);
      await closeApp(tester);
    });

    testWidgets('the surf rests while the game is paused', (tester) async {
      await openGame(tester);
      final state = sceneries(tester).first.$1;
      await tester.tap(find.byTooltip('Pause'));
      await let(tester, 1);
      final paused = state.time;
      await let(tester, 2);
      expect(state.time, paused);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await closeApp(tester);
    });

    testWidgets('the board and the islands move on the same frames', (
      tester,
    ) async {
      await openGame(tester);
      // Count the frames on which either of them is drawn afresh: were
      // they out of step, it would be every frame instead of every other.
      final scenery = sceneries(tester).first.$1;
      var moves = 0;
      double? last;
      for (var k = 0; k < 120; k++) {
        await tester.pump(const Duration(microseconds: 16667));
        if (scenery.time != last) moves++;
        last = scenery.time;
      }
      expect(moves, inInclusiveRange(55, 65));
      await closeApp(tester);
    });
  });
}
