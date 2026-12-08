import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio between two opaque colors (1 = none, 21 = max).
double contrast(Color a, Color b) {
  double channel(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double luminance(Color c) =>
      0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
  final la = luminance(a);
  final lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

final rainPaint = find.byKey(const ValueKey('rain'));

GameServices rainyGame({KeyValueStore? store}) => GameServices.inMemory(
  gameId: 'rainy',
  store: store,
  themes: CalmThemes.rainy,
  ambienceSound: AmbienceSound.rain,
);

RecordingAmbiencePlayer playerOf(GameServices services) =>
    services.ambience.player as RecordingAmbiencePlayer;

/// A small game in the shared shell: a home page with a board-like card
/// on it, and a second page to open.
Widget app(GameServices services, {bool reduceMotion = false}) {
  final game = CalmGameApp(
    services: services,
    title: 'Test',
    tutorialPages: const [],
    homeBuilder: (context, _) => CalmScaffold(
      appBar: AppBar(title: const Text('Home')),
      body: Column(
        children: [
          Container(
            key: const ValueKey('board'),
            height: 200,
            color: CalmColors.of(context).surface,
            alignment: Alignment.center,
            child: const Text('5'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const GameSettingsScreen(
                  onHowToPlay: _nothing,
                  howToPlaySubtitle: '',
                  adsRemovedMessage: '',
                  largerTextSubtitle: '',
                ),
              ),
            ),
            child: const Text('Open settings'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('A plain page')),
              ),
            ),
            child: const Text('Open a plain page'),
          ),
        ],
      ),
    ),
  );
  return reduceMotion
      ? MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: game,
        )
      : game;
}

void _nothing(BuildContext _) {}

Future<GameServices> pastTheTutorial(GameServices services) async {
  await services.settings.setTutorialSeen(true);
  return services;
}

void main() {
  group('the rainy theme', () {
    test('is one more look, with an id that must never change', () {
      expect(CalmThemes.rain.id, 'rain');
      expect(CalmThemes.rain.name, 'Rainy');
      expect(CalmThemes.rain.colors, CalmColors.rain);
      expect(CalmThemes.byId('rain'), CalmThemes.rain);
      expect(CalmThemes.rain.backdrop, isNotNull);
      for (final theme in CalmThemes.all) {
        expect(theme.backdrop, isNull, reason: '${theme.name} is plain');
      }
    });

    test('a game can make it its own look and keep the others on offer', () {
      expect(CalmThemes.rainy.first, CalmThemes.rain);
      expect(CalmThemes.rainy.skip(1), CalmThemes.all);
      expect(
        CalmThemes.all,
        isNot(contains(CalmThemes.rain)),
        reason: 'games that did not ask for it are not given it',
      );
    });

    test('is soft blue-grey', () {
      for (final color in [
        CalmColors.rain.background,
        CalmColors.rain.surface,
        CalmColors.rain.surfaceHigh,
        CalmColors.rain.boxLine,
      ]) {
        final hsl = HSLColor.fromColor(color);
        expect(hsl.hue, inInclusiveRange(195, 225), reason: 'blue: $color');
        expect(hsl.saturation, lessThan(0.3), reason: 'greyed: $color');
      }
    });

    test('the board is at least as easy to read as in Midnight', () {
      const rain = CalmColors.rain;
      const midnight = CalmColors.calm;
      // Each pair is something drawn on the board, against the board.
      final onTheBoard = <String, Color Function(CalmColors)>{
        'the puzzle\'s digits': (c) => c.text,
        'the player\'s digits': (c) => c.accent,
        'notes': (c) => c.textMuted,
        'wrong digits': (c) => c.error,
        'the lines round the boxes': (c) => c.boxLine,
        'the lines between cells': (c) => c.gridLine,
      };
      for (final MapEntry(key: what, value: color) in onTheBoard.entries) {
        expect(
          contrast(color(rain), rain.surface),
          greaterThanOrEqualTo(contrast(color(midnight), midnight.surface)),
          reason: what,
        );
      }
      // A selected cell, and one holding the same number, are tinted with
      // the accent color; the selection's row, column and box with a
      // little white. Digits must be as clear on those as in Midnight too.
      Color tinted(CalmColors c, Color tint, double alpha) =>
          Color.alphaBlend(tint.withValues(alpha: alpha), c.surface);
      final cells = <String, Color Function(CalmColors)>{
        'the selected cell': (c) => tinted(c, c.accent, 0.34),
        'a cell with the same number': (c) => tinted(c, c.accent, 0.20),
        'the row, column and box': (c) => tinted(c, Colors.white, 0.05),
      };
      for (final MapEntry(key: where, value: cell) in cells.entries) {
        for (final digit in [
          (CalmColors c) => c.text,
          (CalmColors c) => c.accent,
        ]) {
          expect(
            contrast(digit(rain), cell(rain)),
            greaterThanOrEqualTo(contrast(digit(midnight), cell(midnight))),
            reason: where,
          );
        }
      }
    });

    test('text on the window itself is easy to read as well', () {
      const c = CalmColors.rain;
      // The window is the page color at its lightest (the top)...
      expect(contrast(c.text, c.background), greaterThan(11));
      expect(contrast(c.textMuted, c.background), greaterThan(4.5));
      expect(contrast(c.accent, c.background), greaterThan(7));
      // ...except where a far-off light is behind the text. Even on the
      // brightest of those, text keeps the contrast asked of small print.
      for (final light in [RainBackdrop.warmLight, RainBackdrop.coolLight]) {
        final lit = Color.alphaBlend(
          light.withValues(alpha: RainBackdrop.brightestLight),
          c.background,
        );
        expect(contrast(c.text, lit), greaterThan(7));
        expect(contrast(c.textMuted, lit), greaterThan(4.5));
        expect(contrast(c.accent, lit), greaterThan(4.5));
      }
    });
  });

  group('which theme a game shows', () {
    test('a game starts with the first of its themes', () {
      expect(GameServices.inMemory().theme, CalmThemes.midnight);
      expect(rainyGame().theme, CalmThemes.rain);
    });

    test('the player\'s pick wins, if the game offers it and it is '
        'unlocked', () async {
      final services = rainyGame();
      expect(services.settings.themeId, isNull);
      await services.settings.setThemeId('midnight');
      expect(services.theme, CalmThemes.midnight);
      await services.settings.setThemeId('rain');
      expect(services.theme, CalmThemes.rain);

      // Locked (Forest takes a 7-day streak): the game's own look.
      await services.settings.setThemeId('forest');
      expect(services.theme, CalmThemes.rain);

      // A theme saved by a game that has it means nothing to one that
      // does not.
      final plain = GameServices.inMemory();
      await plain.settings.setThemeId('rain');
      expect(plain.theme, CalmThemes.midnight);
    });

    testWidgets('the picker shows the game\'s own list', (tester) async {
      final services = await pastTheTutorial(rainyGame());
      await tester.pumpWidget(app(services));
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      for (final theme in CalmThemes.rainy) {
        expect(find.byKey(ValueKey('theme-${theme.id}')), findsOneWidget);
      }
      expect(find.bySemanticsLabel('Rainy theme, selected'), findsOneWidget);
      expect(find.bySemanticsLabel('Midnight theme, unlocked'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'five fit in a row');

      await tester.tap(find.byKey(const ValueKey('theme-midnight')));
      await tester.pumpAndSettle();
      expect(services.theme, CalmThemes.midnight);
      expect(find.bySemanticsLabel('Rainy theme, unlocked'), findsOneWidget);
    });
  });

  group('the rain behind the pages', () {
    testWidgets('is behind the page, never over it', (tester) async {
      final services = await pastTheTutorial(rainyGame());
      await tester.pumpWidget(app(services));
      expect(find.byType(RainBackdrop), findsOneWidget);

      // The backdrop and the page are stacked, the backdrop first (so it
      // is painted first, under everything the page draws).
      final stack = tester.widget<Stack>(
        find
            .ancestor(
              of: find.byType(RainBackdrop),
              matching: find.byType(Stack),
            )
            .first,
      );
      expect(stack.children, hasLength(2));
      expect(
        find.descendant(
          of: find.byWidget(stack.children.first),
          matching: find.byType(RainBackdrop),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byWidget(stack.children.last),
          matching: find.byType(Scaffold),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(Scaffold),
          matching: find.byType(RainBackdrop),
        ),
        findsNothing,
      );

      // The page lets it show through; what the page draws does not.
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, Colors.transparent);
      expect(
        Theme.of(tester.element(find.text('Home'))).appBarTheme.backgroundColor,
        Colors.transparent,
      );
      final board = tester.widget<Container>(
        find.byKey(const ValueKey('board')),
      );
      expect(board.color, CalmColors.rain.surface);
      expect(board.color!.a, 1.0, reason: 'nothing shows through the board');

      // It takes no taps and says nothing to screen readers.
      await tester.tap(find.text('Open a plain page'));
      await tester.pumpAndSettle();
      expect(find.text('A plain page'), findsOneWidget);
    });

    testWidgets('the other themes have none', (tester) async {
      final services = await pastTheTutorial(rainyGame());
      await services.settings.setThemeId('midnight');
      await tester.pumpWidget(app(services));
      expect(find.byType(RainBackdrop), findsNothing);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, isNull);
      expect(
        Theme.of(tester.element(find.text('Home'))).scaffoldBackgroundColor,
        CalmColors.calm.background,
      );
      expect(
        Theme.of(tester.element(find.text('Home'))).appBarTheme.backgroundColor,
        CalmColors.calm.background,
      );
    });

    testWidgets('changing theme keeps the page where it was', (tester) async {
      tester.view.physicalSize = const Size(390, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final services = await pastTheTutorial(rainyGame());
      await tester.pumpWidget(app(services));
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      final list = tester.state<ScrollableState>(find.byType(Scrollable).first);
      list.position.jumpTo(120);
      await tester.pumpAndSettle();
      expect(list.position.pixels, 120);

      await services.settings.setThemeId('midnight');
      await tester.pumpAndSettle();
      expect(find.byType(RainBackdrop), findsNothing);
      expect(list.mounted, isTrue, reason: 'the same page, not a new one');
      expect(list.position.pixels, 120);

      await services.settings.setThemeId('rain');
      await tester.pumpAndSettle();
      expect(
        find.byType(RainBackdrop, skipOffstage: false),
        findsNWidgets(2),
        reason: 'this page and the one under it',
      );
      expect(list.position.pixels, 120);
    });

    group('moving', () {
      setUp(() => AmbientMotion.enabled = true);
      tearDown(() => AmbientMotion.enabled = false);

      testWidgets('it falls about thirty times a second, not sixty', (
        tester,
      ) async {
        final services = await pastTheTutorial(rainyGame());
        await tester.pumpWidget(app(services));
        await tester.pump(const Duration(milliseconds: 100));
        expect(rainPaint, paints..line(), reason: 'rain is falling');

        var redrawn = 0;
        final painter = tester.widget<CustomPaint>(rainPaint).painter!;
        void count() => redrawn++;
        painter.addListener(count);
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(microseconds: 16667));
        }
        painter.removeListener(count);
        // Two seconds at sixty frames a second.
        expect(redrawn, inInclusiveRange(56, 62));
        expect(RainBackdrop.framesPerSecond, 30);
      });

      testWidgets('it rests while another page covers it', (tester) async {
        final services = await pastTheTutorial(rainyGame());
        await tester.pumpWidget(app(services));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.binding.hasScheduledFrame, isTrue);

        await tester.tap(find.text('Open a plain page'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        // (One more frame: the page underneath is told it is covered.)
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('A plain page'), findsOneWidget);
        expect(
          tester.binding.hasScheduledFrame,
          isFalse,
          reason: 'nothing on screen moves any more',
        );
      });

      testWidgets('with Reduce motion nothing moves: drops on the glass, '
          'no rain falling', (tester) async {
        final services = await pastTheTutorial(rainyGame());
        await tester.pumpWidget(app(services, reduceMotion: true));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(RainBackdrop), findsOneWidget);
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(rainPaint, isNot(paints..line()));
        expect(rainPaint, paints..circle(), reason: "drops on the glass");
      });

      testWidgets('the game\'s own Reduce motion switch stops it too', (
        tester,
      ) async {
        final services = await pastTheTutorial(rainyGame());
        await tester.pumpWidget(app(services));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.binding.hasScheduledFrame, isTrue);

        await services.settings.setReduceMotion(true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(rainPaint, isNot(paints..line()));

        await services.settings.setReduceMotion(false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(rainPaint, paints..line());
      });
    });

    testWidgets('in tests it is still, so "until nothing moves" comes', (
      tester,
    ) async {
      expect(AmbientMotion.enabled, isFalse);
      final services = await pastTheTutorial(rainyGame());
      await tester.pumpWidget(app(services));
      await tester.pumpAndSettle();
      expect(rainPaint, isNot(paints..line()));
    });
  });

  group('the rain sound', () {
    test('plays while the game is open, in front, and switched on', () async {
      final services = rainyGame();
      final player = playerOf(services);
      final ambience = services.ambience;
      expect(services.settings.ambienceEnabled, isTrue, reason: 'on at first');
      expect(player.log, isEmpty, reason: 'nothing before the game is open');

      ambience.open();
      await pumpEventQueue();
      expect(player.log, ['start ${GameSounds.rain}']);
      expect(ambience.isPlaying, isTrue);

      // Into the background and back.
      ambience.setInFront(false);
      await pumpEventQueue();
      expect(player.playing, isFalse);
      ambience.setInFront(true);
      await pumpEventQueue();
      expect(player.playing, isTrue);

      // Switched off and on in Settings.
      await services.settings.setAmbienceEnabled(false);
      await pumpEventQueue();
      expect(player.playing, isFalse);
      await services.settings.setAmbienceEnabled(true);
      await pumpEventQueue();
      expect(player.playing, isTrue);

      await ambience.close();
      await pumpEventQueue();
      expect(player.playing, isFalse);
      expect(player.log.last, 'stop');
    });

    test('the switch is remembered', () async {
      final store = MemoryStore();
      await rainyGame(store: store).settings.setAmbienceEnabled(false);
      final again = rainyGame(store: store);
      expect(again.settings.ambienceEnabled, isFalse);
      again.ambience.open();
      await pumpEventQueue();
      expect(playerOf(again).log, isEmpty);
    });

    test('is quiet while a video ad plays', () async {
      final services = rainyGame();
      final player = playerOf(services);
      services.ambience.open();
      await pumpEventQueue();

      var duringTheAd = true;
      final result = await services.ambience.quietWhile(() async {
        await pumpEventQueue();
        duringTheAd = player.playing;
        return 'watched';
      });
      expect(result, 'watched');
      expect(duringTheAd, isFalse);
      await pumpEventQueue();
      expect(player.playing, isTrue, reason: 'back when the ad is over');

      // An ad that fails must not leave the game silent.
      await expectLater(
        services.ambience.quietWhile<void>(() async => throw StateError('ad')),
        throwsStateError,
      );
      await pumpEventQueue();
      expect(player.playing, isTrue);
    });

    test('a browser that wants a touch first gets one more try on the '
        'first touch', () async {
      final services = rainyGame();
      final player = playerOf(services)..allowed = false;
      services.ambience.open();
      await pumpEventQueue();
      expect(services.ambience.isPlaying, isFalse);
      expect(player.log, hasLength(1), reason: 'asked once, not over and over');

      player.allowed = true;
      services.ambience.nudge();
      await pumpEventQueue();
      expect(services.ambience.isPlaying, isTrue);

      // Later touches do nothing.
      services.ambience.nudge();
      await pumpEventQueue();
      expect(player.log, hasLength(2));
    });

    test('a game without one plays nothing', () async {
      final services = GameServices.inMemory();
      expect(services.ambience.sound, isNull);
      services.ambience.open();
      services.ambience.nudge();
      await pumpEventQueue();
      expect(playerOf(services).log, isEmpty);
    });

    testWidgets('the app starts it, rests it in the background and stops '
        'it on the way out', (tester) async {
      final services = await pastTheTutorial(rainyGame());
      final player = playerOf(services);
      await tester.pumpWidget(app(services));
      await tester.pump();
      expect(player.playing, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(player.playing, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(player.playing, isTrue);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(player.playing, isFalse);
    });

    testWidgets('a touch anywhere is the nudge a browser needs', (
      tester,
    ) async {
      final services = await pastTheTutorial(rainyGame());
      final player = playerOf(services)..allowed = false;
      await tester.pumpWidget(app(services));
      await tester.pump();
      expect(player.playing, isFalse);

      player.allowed = true;
      await tester.tapAt(const Offset(200, 500));
      await tester.pump();
      expect(player.playing, isTrue);
    });

    testWidgets('Settings has a switch for it, in games that have it', (
      tester,
    ) async {
      final services = await pastTheTutorial(rainyGame());
      final player = playerOf(services);
      await tester.pumpWidget(app(services));
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      final tile = find.widgetWithText(SwitchListTile, 'Rain sound');
      await tester.ensureVisible(tile);
      expect(find.text('Soft rain in the background'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      expect(player.playing, isTrue);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(services.settings.ambienceEnabled, isFalse);
      expect(player.playing, isFalse);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(player.playing, isTrue);

      // Sound effects are a separate switch, still off until asked for.
      expect(services.settings.soundEnabled, isFalse);
    });

    testWidgets('a game without it has no such switch', (tester) async {
      final services = await pastTheTutorial(GameServices.inMemory());
      await tester.pumpWidget(app(services));
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      expect(find.text('Rain sound', skipOffstage: false), findsNothing);
      expect(find.text('Sound effects', skipOffstage: false), findsOneWidget);
    });
  });

  group('the rain sound file', () {
    const sound = AmbienceSound.rain;
    // The asset name is the file's place under lib/, for a game to name
    // in its own pubspec.yaml.
    final file = File(sound.asset.replaceFirst('packages/game_core/', 'lib/'));
    late int rate;
    late Float64List samples;

    setUpAll(() {
      final bytes = file.readAsBytesSync();
      final header = ByteData.sublistView(bytes, 0, 44);
      rate = header.getUint32(24, Endian.little);
      final data = ByteData.sublistView(bytes, 44);
      samples = Float64List(data.lengthInBytes ~/ 2);
      for (var i = 0; i < samples.length; i++) {
        samples[i] = data.getInt16(i * 2, Endian.little) / 32768;
      }
    });

    double loudness(int from, int to) {
      var sum = 0.0;
      for (var i = from; i < to; i++) {
        sum += samples[i] * samples[i];
      }
      return math.sqrt(sum / (to - from));
    }

    double decibels(double a, double b) => 20 * math.log(a / b) / math.ln10;

    test('is a plain WAV file of the length the game expects, and is not '
        'bundled with games that do not ask for it', () {
      expect(sound.asset, GameSounds.rain);
      expect(file.existsSync(), isTrue);
      final bytes = file.readAsBytesSync();
      expect(bytes.length, lessThan(600 * 1024));
      final header = ByteData.sublistView(bytes, 0, 44);
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      expect(header.getUint16(20, Endian.little), 1, reason: 'plain PCM');
      expect(header.getUint16(22, Endian.little), 1, reason: 'mono');
      expect(header.getUint16(34, Endian.little), 16, reason: '16-bit');
      expect(
        samples.length / rate,
        closeTo(sound.length.inMilliseconds / 1000, 0.01),
      );

      expect(GameSounds.all, isNot(contains(GameSounds.rain)));
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, isNot(contains('ambience')));
      expect(
        Directory('assets').listSync(recursive: true).map((f) => f.path),
        isNot(contains(endsWith('rain.wav'))),
      );
    });

    test('is quiet, with no loud moments', () {
      final edge = sound.overlap.inSeconds * rate;
      final steady = loudness(edge, samples.length - edge);
      expect(steady, inInclusiveRange(0.04, 0.09), reason: 'about -23 dB');
      expect(samples.map((s) => s.abs()).reduce(math.max), lessThan(0.45));
      expect(sound.volume, lessThanOrEqualTo(0.4));
      // No tenth of a second stands out from the rest.
      final tenth = rate ~/ 10;
      for (var i = edge; i + tenth < samples.length - edge; i += tenth) {
        expect(decibels(loudness(i, i + tenth), steady).abs(), lessThan(4.5));
      }
    });

    test('fades in and out, and overlapped with itself has no seam', () {
      final twentieth = rate ~/ 20;
      expect(loudness(0, twentieth), lessThan(0.004));
      expect(
        loudness(samples.length - twentieth, samples.length),
        lessThan(0.004),
      );

      // The way the game plays it: the next copy starts one period after
      // the last. Listen across the join, a quarter of a second at a time.
      final period = sound.period.inSeconds * rate;
      final joined = Float64List(period + samples.length);
      for (var i = 0; i < samples.length; i++) {
        joined[i] += samples[i];
        joined[i + period] += samples[i];
      }
      final edge = sound.overlap.inSeconds * rate;
      final steady = loudness(edge, samples.length - edge);
      double window(int from) {
        var sum = 0.0;
        for (var i = from; i < from + rate ~/ 4; i++) {
          sum += joined[i] * joined[i];
        }
        return math.sqrt(sum / (rate ~/ 4));
      }

      for (var at = period - rate; at < period + edge + rate; at += rate ~/ 4) {
        expect(
          decibels(window(at), steady).abs(),
          lessThan(2.5),
          reason: 'at ${at / rate} s',
        );
      }
    });
  });
}
