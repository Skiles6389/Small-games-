import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/game/game_controller.dart';
import 'package:sudoku/widgets/number_pad.dart';
import 'package:sudoku/widgets/sudoku_board.dart';
import 'package:sudoku/widgets/sudoku_mark.dart';

import 'sudoku_services.dart';

final today = DateTime(2026, 12, 8, 10);

void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<GameServices> returningPlayer({KeyValueStore? store}) async {
  final services = sudokuServices(store: store);
  await services.settings.setTutorialSeen(true);
  return services;
}

/// Starts the app with a saved game and opens it.
Future<GameController> openGame(
  WidgetTester tester,
  GameServices services,
) async {
  final c = await GameController.newGame(services, Difficulty.easy, seed: 5);
  await c.save();
  await tester.pumpWidget(SudokuApp(services: services, clock: () => today));
  await tester.tap(find.textContaining('Continue'));
  await tester.pumpAndSettle();
  return c;
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

CalmColors appColors(WidgetTester tester) =>
    CalmColors.of(tester.element(find.byType(Scaffold).first));

RecordingAmbiencePlayer rainSound(GameServices services) =>
    services.ambience.player as RecordingAmbiencePlayer;

void main() {
  String read(String path) => File(path).readAsStringSync();

  group('the game is set up as a rainy one', () {
    test('its themes are the rainy one first, then the family\'s four', () {
      expect(sudokuThemes.first, CalmThemes.rain);
      expect(sudokuThemes.skip(1), [
        CalmThemes.midnight,
        CalmThemes.forest,
        CalmThemes.dusk,
        CalmThemes.ember,
      ]);
      expect(sudokuAmbience, AmbienceSound.rain);
    });

    test('the real app is started with them', () {
      final main = read('lib/main.dart');
      expect(main, contains('themes: sudokuThemes,'));
      expect(main, contains('ambienceSound: sudokuAmbience,'));
    });

    test('the rain sound is bundled with this game', () {
      // The file lives in game_core, which leaves it to each game to
      // take it: by its asset name, in the game's own pubspec.yaml.
      expect(read('pubspec.yaml'), contains('    - ${sudokuAmbience.asset}\n'));
      expect(
        File(
          sudokuAmbience.asset.replaceFirst(
            'packages/game_core/',
            '../../packages/game_core/lib/',
          ),
        ).existsSync(),
        isTrue,
      );
    });
  });

  group('the rainy look', () {
    testWidgets('is what a new player sees, on every screen', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      expect(appColors(tester), CalmColors.rain);
      expect(find.byType(RainBackdrop), findsOneWidget);
      expect(find.byType(SudokuMark), findsOneWidget);
      expect(find.text('Numbers for a rainy day'), findsOneWidget);

      for (final tooltip in ['Statistics', 'Settings']) {
        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
        expect(find.byType(RainBackdrop), findsOneWidget, reason: tooltip);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('streak-count')));
      await tester.pumpAndSettle();
      expect(find.byType(RainBackdrop), findsOneWidget, reason: 'rewards');
      await closeApp(tester);
    });

    testWidgets('the first-run cards have it too', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(
        SudokuApp(services: sudokuServices(), clock: () => today),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fill the grid'), findsOneWidget);
      expect(find.byType(RainBackdrop), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('the rain is behind the board and the keys, never over a '
        'digit', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      final c = await openGame(tester, services);
      expect(find.byType(RainBackdrop), findsOneWidget);

      // The rain is not part of the page: it is under it.
      expect(
        find.descendant(
          of: find.byType(Scaffold),
          matching: find.byType(RainBackdrop),
        ),
        findsNothing,
      );

      // The board is one solid panel over it...
      final panel = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(SudokuBoard),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(panel.color, CalmColors.rain.surface);
      expect(panel.color.a, 1.0);
      final boardRect = tester.getRect(find.byType(SudokuBoard));
      for (var i = 0; i < 81; i++) {
        final cell = tester.getRect(find.byKey(ValueKey('cell-$i')));
        expect(
          boardRect.contains(cell.center),
          isTrue,
          reason: 'cell $i is on the panel',
        );
      }

      // ...and so is every key of the number pad.
      for (var d = 1; d <= 9; d++) {
        final key = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(ValueKey('pad-$d')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(key.color, CalmColors.rain.surface, reason: 'key $d');
      }
      expect(find.byType(NumberPad), findsOneWidget);
      c.dispose();
      await closeApp(tester);
    });

    testWidgets('the other themes are plain, as they always were', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      await services.settings.setThemeId('midnight');
      final c = await openGame(tester, services);
      expect(appColors(tester), CalmColors.calm);
      expect(find.byType(RainBackdrop), findsNothing);
      final key = tester.widget<Material>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('pad-1')),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(key.color, Colors.transparent);
      c.dispose();
      await closeApp(tester);
    });

    testWidgets('a player who picked Midnight keeps it', (tester) async {
      usePhoneScreen(tester);
      final store = MemoryStore();
      final services = await returningPlayer(store: store);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Rainy theme, selected'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('theme-midnight')));
      await tester.pumpAndSettle();
      expect(appColors(tester), CalmColors.calm);
      await closeApp(tester);

      final reopened = await returningPlayer(store: store);
      await tester.pumpWidget(
        SudokuApp(services: reopened, clock: () => today),
      );
      expect(appColors(tester), CalmColors.calm);
      expect(find.byType(RainBackdrop), findsNothing);
      await closeApp(tester);
    });

    testWidgets('with the rain really falling, a game plays as usual', (
      tester,
    ) async {
      AmbientMotion.enabled = true;
      addTearDown(() => AmbientMotion.enabled = false);
      usePhoneScreen(tester);
      final services = await returningPlayer();
      final c = await GameController.newGame(
        services,
        Difficulty.easy,
        seed: 5,
      );
      final empty = c.game.values.indexOf(0);
      final answer = c.game.solution[empty];
      await c.save();
      c.dispose();
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      // (Nothing ever settles while it rains: move the clock on by hand.)
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.textContaining('Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const ValueKey('rain')),
        paints..line(),
        reason: 'rain is falling behind the game',
      );

      await tester.tap(find.byKey(ValueKey('cell-$empty')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(ValueKey('pad-$answer')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.descendant(
          of: find.byKey(ValueKey('cell-$empty')),
          matching: find.text('$answer'),
        ),
        findsOneWidget,
      );

      // With Reduce motion it stops: there is a switch for it in
      // Settings (the phone's own setting does the same).
      await tester.tap(find.byTooltip('Settings'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final tile = find.widgetWithText(SwitchListTile, 'Reduce motion');
      await tester.dragUntilVisible(
        tile,
        find.byType(ListView),
        const Offset(0, -200),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('No falling rain, no confetti'), findsOneWidget);
      await tester.tap(tile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(services.settings.reduceMotion, isTrue);
      expect(find.byKey(const ValueKey('rain')), isNot(paints..line()));
      await tester.pumpAndSettle();
      expect(find.byType(RainBackdrop), findsOneWidget, reason: 'still there');
      await closeApp(tester);
    });
  });

  group('the rain sound', () {
    testWidgets('plays from the start, quietly, until it is switched off '
        'in Settings', (tester) async {
      usePhoneScreen(tester);
      final store = MemoryStore();
      final services = await returningPlayer(store: store);
      final sound = rainSound(services);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.pump();
      expect(sound.log, ['start ${GameSounds.rain}']);
      expect(sudokuAmbience.volume, lessThanOrEqualTo(0.4));

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      final tile = find.widgetWithText(SwitchListTile, 'Rain sound');
      await tester.scrollUntilVisible(tile, 200);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(sound.playing, isFalse);
      await closeApp(tester);

      // Still off the next time the game is opened.
      final reopened = await returningPlayer(store: store);
      await tester.pumpWidget(
        SudokuApp(services: reopened, clock: () => today),
      );
      await tester.pump();
      expect(rainSound(reopened).log, isEmpty);
      await closeApp(tester);
    });

    testWidgets('stops when the game is put away and comes back with it', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      final sound = rainSound(services);
      await tester.pumpWidget(
        SudokuApp(services: services, clock: () => today),
      );
      await tester.pump();
      expect(sound.playing, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(sound.playing, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(sound.playing, isTrue);
      await closeApp(tester);
      expect(sound.playing, isFalse);
    });

    testWidgets('is quiet while a video for a hint plays', (tester) async {
      usePhoneScreen(tester);
      final services = await returningPlayer();
      final sound = rainSound(services);
      final c = await openGame(tester, services);
      expect(sound.playing, isTrue);

      final before = sound.log.length;
      await tester.tap(find.byKey(const ValueKey('action-hint')));
      await tester.pumpAndSettle();
      expect(sound.log.skip(before), [
        'stop',
        'start ${GameSounds.rain}',
      ], reason: 'off for the video, back after it');
      expect(sound.playing, isTrue);
      c.dispose();
      await closeApp(tester);
    });
  });

  group('the icon', () {
    (int, int) pngSize(String path) {
      final bytes = File(path).readAsBytesSync();
      final data = bytes.buffer.asByteData();
      return (data.getUint32(16), data.getUint32(20));
    }

    test('the browser\'s icons are there in the sizes the page asks for', () {
      const sizes = {
        'web/favicon.png': 64,
        'web/icons/Icon-192.png': 192,
        'web/icons/Icon-512.png': 512,
        'web/icons/Icon-maskable-192.png': 192,
        'web/icons/Icon-maskable-512.png': 512,
        'web/icons/apple-touch-icon.png': 180,
      };
      for (final MapEntry(key: path, value: size) in sizes.entries) {
        expect(pngSize(path), (size, size), reason: path);
      }
    });

    testWidgets('is the rainy one: a blue-grey sky, the lit tile in the '
        'middle with a raindrop on it', (tester) async {
      final pixels = await tester.runAsync(() async {
        final bytes = File('store/icon-1024.png').readAsBytesSync();
        final codec = await ui.instantiateImageCodec(bytes);
        final image = (await codec.getNextFrame()).image;
        expect((image.width, image.height), (1024, 1024));
        final data = await image.toByteData();
        image.dispose();
        return data!;
      });
      Color at(int x, int y) {
        final i = (y * 1024 + x) * 4;
        return Color.fromARGB(
          255,
          pixels!.getUint8(i),
          pixels.getUint8(i + 1),
          pixels.getUint8(i + 2),
        );
      }

      bool close(Color a, Color b) =>
          (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs() < 0.06;

      // The sky: blue-grey, lighter at the top than at the bottom.
      final top = HSLColor.fromColor(at(512, 30));
      final bottom = HSLColor.fromColor(at(512, 1000));
      for (final sky in [top, bottom]) {
        expect(sky.hue, inInclusiveRange(195, 225));
        expect(sky.saturation, lessThan(0.3));
      }
      expect(top.lightness, greaterThan(bottom.lightness));
      // The middle tile is lit in the rainy theme's accent color, and the
      // drop on it is dark.
      expect(close(at(432, 512), CalmColors.rain.accent), isTrue);
      expect(close(at(592, 512), CalmColors.rain.accent), isTrue);
      expect(at(512, 542).computeLuminance(), lessThan(0.03));
      // A corner tile is dark, with a light digit somewhere on it.
      expect(at(190, 190).computeLuminance(), lessThan(0.03));
      var lightest = 0.0;
      for (var x = 200; x < 340; x += 2) {
        for (var y = 200; y < 340; y += 2) {
          final l = at(x, y).computeLuminance();
          if (l > lightest) lightest = l;
        }
      }
      expect(lightest, greaterThan(0.8), reason: 'the 5 in the corner');
    });
  });
}
