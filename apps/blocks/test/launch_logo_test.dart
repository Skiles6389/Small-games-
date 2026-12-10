import 'dart:io';
import 'dart:typed_data';

import 'package:blocks/app.dart';
import 'package:blocks/game/block_game.dart';
import 'package:blocks/theme/neon_arcade.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// The studio logo on the native launch screens and the in-app intro must
/// match Sudoku / Minefield (same asset, black background, same size).
void main() {
  Future<GameServices> returningPlayer() async {
    final services = GameServices.inMemory(
      gameId: BlockGame.gameId,
      ownSettings: true,
      themes: blocksThemes,
    );
    await services.settings.setTutorialSeen(true);
    return services;
  }

  String read(String path) => File(path).readAsStringSync();

  (int, int) pngSize(String path) {
    final bytes = File(path).readAsBytesSync();
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    // IHDR: width and height at bytes 16 and 20 (big-endian).
    return (data.getUint32(16), data.getUint32(20));
  }

  group('native launch screens', () {
    test('iOS LaunchScreen is the studio logo on black', () {
      final launch = read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
      expect(
        launch,
        contains(
          '<color key="backgroundColor" red="0" green="0" blue="0" alpha="1"',
        ),
      );
      expect(launch, contains('contentMode="center" image="LaunchImage"'));
      const folder = 'ios/Runner/Assets.xcassets/LaunchImage.imageset';
      for (final (name, scale) in [
        ('LaunchImage.png', 1),
        ('LaunchImage@2x.png', 2),
        ('LaunchImage@3x.png', 3),
      ]) {
        final (width, height) = pngSize('$folder/$name');
        expect(width, const StudioIntro(child: SizedBox()).logoWidth * scale);
        expect(width / height, closeTo(StudioLogo.aspectRatio, 0.01));
      }
    });

    test('Android launch screen is the same logo on black', () {
      const res = 'android/app/src/main/res';
      for (final folder in ['drawable', 'drawable-v21']) {
        final background = read('$res/$folder/launch_background.xml');
        expect(background, contains('@android:color/black'));
        expect(background, contains('android:src="@drawable/launch_logo"'));
      }
      for (final (folder, scale) in [
        ('mdpi', 1.0),
        ('hdpi', 1.5),
        ('xhdpi', 2.0),
        ('xxhdpi', 3.0),
        ('xxxhdpi', 4.0),
      ]) {
        final (width, _) = pngSize('$res/drawable-$folder/launch_logo.png');
        expect(width, 240 * scale);
        expect(pngSize('$res/drawable-$folder/launch_splash_icon.png'), (
          (288 * scale).round(),
          (288 * scale).round(),
        ));
      }
      for (final folder in [
        'values',
        'values-night',
        'values-v31',
        'values-night-v31',
      ]) {
        final styles = read('$res/$folder/styles.xml');
        expect(styles, contains('@drawable/launch_background'), reason: folder);
        if (folder.endsWith('v31')) {
          expect(
            styles,
            contains(
              '<item name="android:windowSplashScreenBackground">'
              '@android:color/black</item>',
            ),
          );
          expect(styles, contains('@drawable/launch_splash_icon'));
        }
      }
    });
  });

  group('opening the game', () {
    testWidgets('shows the studio logo for a moment, then the home screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final services = await returningPlayer();
      expect(
        read('lib/main.dart'),
        contains('StudioIntro(logo: logo, child: app)'),
      );
      await tester.pumpWidget(
        BlocksApp(
          services: services,
          introBuilder: (app) => StudioIntro(child: app),
        ),
      );
      final intro = find.byKey(const ValueKey('studio-intro'));
      expect(intro, findsOneWidget);
      expect(find.bySemanticsLabel(StudioLogo.name), findsOneWidget);
      expect(find.text('New game').hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(intro, findsOneWidget, reason: 'about a second and a half');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(intro, findsNothing);
      expect(find.text('New game').hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
