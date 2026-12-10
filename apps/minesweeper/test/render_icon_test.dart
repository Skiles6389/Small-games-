import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minesweeper/widgets/hero_sea.dart';
import 'package:minesweeper/widgets/naval_art.dart';

/// Renders the original HeroSea scene and crops a bold square for the
/// app icon (warship + mine). Writes store/icon-1024.png.
///
///   flutter test test/render_icon_test.dart
void main() {
  testWidgets('render the warship app icon at 1024 from the original scene', (
    tester,
  ) async {
    NavalMotion.ambient = false;
    const scene = Size(1600, 900);
    tester.view.physicalSize = scene;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final theme = CalmTheme.of(CalmThemes.lagoon);
    await tester.pumpWidget(
      Theme(
        data: theme,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(
              size: scene,
              devicePixelRatio: 1,
              disableAnimations: true,
            ),
            child: ColoredBox(
              color: CalmColors.lagoon.background,
              child: const Center(
                child: RepaintBoundary(
                  key: ValueKey('icon-capture'),
                  child: HeroSea(
                    width: 1600,
                    height: 900,
                    framed: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('icon-capture')),
    );
    final png = await tester.runAsync(() async {
      final full = await boundary.toImage(pixelRatio: 1);
      // Tight crop: bow of the ship and a chained mine on turquoise water.
      const crop = Rect.fromLTWH(420, 80, 1024, 1024);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        full,
        crop,
        Rect.fromLTWH(0, 0, crop.width, crop.height),
        Paint(),
      );
      final picture = recorder.endRecording();
      final icon = await picture.toImage(1024, 1024);
      picture.dispose();
      full.dispose();
      final bytes = await icon.toByteData(format: ui.ImageByteFormat.png);
      icon.dispose();
      return bytes!.buffer.asUint8List();
    });

    Directory('store').createSync(recursive: true);
    File('store/icon-1024.png').writeAsBytesSync(png!);
    final capture = Platform.environment['CAPTURE_PATH'];
    if (capture != null) File(capture).writeAsBytesSync(png);
  });
}
