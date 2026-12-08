import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/monetization/admob/app_on_screen.dart';
import 'package:material_ui/material_ui.dart';

final intro = find.byKey(const ValueKey('studio-intro'));

Widget host({
  Duration hold = const Duration(milliseconds: 1200),
  Duration fade = const Duration(milliseconds: 300),
  bool reduceMotion = false,
  VoidCallback? onAppTap,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: StudioIntro(
      hold: hold,
      fade: fade,
      child: Scaffold(
        body: Center(
          child: TextButton(onPressed: onAppTap, child: const Text('The game')),
        ),
      ),
    ),
  ),
);

double opacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.descendant(of: intro, matching: find.byType(FadeTransition)),
    )
    .opacity
    .value;

void main() {
  group('the studio logo', () {
    test('is in the package, as a picture the app can show and as '
        'outlines that stay sharp at any size', () {
      const folder = 'assets/branding';
      // What the app shows: white on nothing.
      expect(
        StudioLogo.asset,
        'packages/game_core/$folder/cng_productions_logo_white.png',
      );
      final shown = File('$folder/cng_productions_logo_white.png')
          .readAsBytesSync();
      expect(shown.sublist(1, 4), 'PNG'.codeUnits);
      expect(shown[25], 6, reason: 'RGBA: see-through round the logo');
      final width = shown.buffer.asByteData().getUint32(16);
      final height = shown.buffer.asByteData().getUint32(20);
      expect(width / height, closeTo(StudioLogo.aspectRatio, 0.001));
      expect(width, greaterThanOrEqualTo(1440), reason: 'sharp at 3x');
      // The full logo, white on black, big.
      final full = File('$folder/cng_productions_logo.png').readAsBytesSync();
      expect(full[25], 2, reason: 'RGB: no transparency');
      expect(
        full.buffer.asByteData().getUint32(16),
        greaterThanOrEqualTo(3000),
      );
      // And as vectors.
      for (final name in [
        'cng_productions_logo.svg',
        'cng_productions_logo_white.svg',
      ]) {
        final svg = File('$folder/$name').readAsStringSync();
        expect(svg, startsWith('<svg '));
        expect(svg, contains('CnG Productions'));
        expect(svg, isNot(contains('<text')), reason: 'no font needed');
        expect(svg, isNot(contains('<image')), reason: 'outlines only');
      }
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('- $folder/cng_productions_logo_white.png'),
      );
    });

    testWidgets('can be decoded before the app starts', (tester) async {
      // (Real work, so outside the test's pretend clock.)
      final image = await tester.runAsync(StudioLogo.load);
      expect(image, isA<ui.Image>());
      expect(
        image!.width / image.height,
        closeTo(StudioLogo.aspectRatio, 0.001),
      );
      image.dispose();
    });
  });

  group('StudioIntro', () {
    testWidgets('shows the logo in the middle of a black screen, over the '
        'app', (tester) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host());
      expect(intro, findsOneWidget);
      expect(opacity(tester), 1);
      final box = tester.widget<ColoredBox>(
        find.descendant(of: intro, matching: find.byType(ColoredBox)),
      );
      expect(box.color, Colors.black);
      expect(tester.getRect(intro), const Rect.fromLTWH(0, 0, 390, 844));
      final logo = tester.getRect(
        find.descendant(of: intro, matching: find.byType(AspectRatio)),
      );
      expect(logo.width, 240);
      expect(logo.center.dx, closeTo(195, 0.01));
      expect(logo.center.dy, closeTo(422, 0.01));
      expect(find.bySemanticsLabel(StudioLogo.name), findsOneWidget);
      // The app is there already, underneath, but out of reach.
      expect(find.text('The game'), findsOneWidget);
      expect(find.text('The game').hitTestable(), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('holds for 1.2 seconds, fades for 0.3, and is then gone '
        'for good', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(onAppTap: () => taps++));
      await tester.pump(const Duration(milliseconds: 1150));
      expect(opacity(tester), 1, reason: 'still holding');
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacity(tester), inExclusiveRange(0, 1), reason: 'fading');
      await tester.pump(const Duration(milliseconds: 200));
      expect(intro, findsNothing);
      expect(
        find
            .byType(FadeTransition)
            .evaluate()
            .where(
              (e) =>
                  e.findAncestorWidgetOfExactType<StudioIntro>() != null &&
                  e.findAncestorWidgetOfExactType<Scaffold>() == null,
            ),
        isEmpty,
      );
      // No clock is left running.
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      // The app takes taps again.
      await tester.tap(find.text('The game'));
      expect(taps, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('a tap anywhere skips it: straight into the quick fade, '
        'and never through to the app', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(onAppTap: () => taps++));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tapAt(tester.getCenter(find.text('The game')));
      await tester.pump();
      expect(taps, 0, reason: 'the tap was for the logo');
      await tester.pump(const Duration(milliseconds: 150));
      expect(opacity(tester), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 200));
      expect(intro, findsNothing, reason: 'gone 0.35 s after the tap');
      // A second tap during the fade does not start it over.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(host());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 200));
      final during = opacity(tester);
      await tester.tapAt(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 50));
      expect(opacity(tester), lessThan(during));
      await tester.pumpAndSettle();
      expect(intro, findsNothing);
    });

    testWidgets('with Reduce motion there is no fade: the logo is simply '
        'gone when its time is up, or at a tap', (tester) async {
      await tester.pumpWidget(host(reduceMotion: true));
      await tester.pump(const Duration(milliseconds: 1150));
      expect(opacity(tester), 1);
      await tester.pump(const Duration(milliseconds: 100));
      expect(intro, findsNothing, reason: 'no 0.3 s of fading');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(host(reduceMotion: true));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      expect(intro, findsNothing);
    });

    testWidgets('CalmGameApp shows it over the first screen, and the phone\'s '
        'Reduce motion setting reaches it', (tester) async {
      final services = GameServices.inMemory();
      await services.settings.setTutorialSeen(true);
      await services.settings.setReduceMotion(true);
      await tester.pumpWidget(
        CalmGameApp(
          services: services,
          title: 'Test game',
          tutorialPages: const [],
          introBuilder: (app) => StudioIntro(child: app),
          homeBuilder: (context, clock) =>
              const Scaffold(body: Center(child: Text('Home'))),
        ),
      );
      expect(intro, findsOneWidget);
      expect(find.text('Home').hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 1250));
      expect(intro, findsNothing, reason: 'Reduce motion: no fade');
      expect(find.text('Home').hitTestable(), findsOneWidget);
    });

    testWidgets('without one the app opens straight away', (tester) async {
      final services = GameServices.inMemory();
      await services.settings.setTutorialSeen(true);
      await tester.pumpWidget(
        CalmGameApp(
          services: services,
          title: 'Test game',
          tutorialPages: const [],
          homeBuilder: (context, clock) =>
              const Scaffold(body: Center(child: Text('Home'))),
        ),
      );
      expect(intro, findsNothing);
      expect(find.text('Home').hitTestable(), findsOneWidget);
    });
  });

  group('the tracking prompt waits until the app is on screen', () {
    testWidgets('not while the app is still launching or in the '
        'background', (tester) async {
      await tester.pumpWidget(const SizedBox());
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      var ready = false;
      whenAppIsOnScreen(firstFrame: Future.value()).then((_) => ready = true);
      await tester.pump(const Duration(seconds: 3));
      expect(ready, isFalse, reason: 'not active yet');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 200));
      expect(ready, isFalse, reason: 'a moment for the launch screen to go');
      await tester.pump(const Duration(milliseconds: 500));
      expect(ready, isTrue);
    });

    testWidgets('gives up waiting after a while, so start-up never '
        'hangs', (tester) async {
      await tester.pumpWidget(const SizedBox());
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      var ready = false;
      whenAppIsOnScreen(
        timeout: const Duration(seconds: 5),
        firstFrame: Future.value(),
      ).then((_) => ready = true);
      await tester.pump(const Duration(seconds: 4));
      expect(ready, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(ready, isTrue);
    });
  });
}
