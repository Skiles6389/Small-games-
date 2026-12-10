import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minesweeper/widgets/hero_sea_art.dart';
import 'package:minesweeper/widgets/naval_art.dart';

/// Renders the warship app icon to store/icon-1024.png (and optional
/// CAPTURE_PATH). Run:
///
///   flutter test test/render_icon_test.dart
class _IconPainter extends CustomPainter {
  _IconPainter(this.palette);

  final NavalPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    HeroSeaArt.paintAppIcon(canvas, size, palette);
  }

  @override
  bool shouldRepaint(covariant _IconPainter old) => false;
}

void main() {
  testWidgets('render the warship app icon at 1024', (tester) async {
    const size = 1024.0;
    tester.view.physicalSize = const Size(size, size);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final palette = NavalPalette.of(CalmColors.lagoon);
    await tester.pumpWidget(
      ColoredBox(
        color: Colors.black,
        child: Center(
          child: RepaintBoundary(
            child: CustomPaint(
              size: const Size(size, size),
              painter: _IconPainter(palette),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary),
    );
    final png = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return bytes!.buffer.asUint8List();
    });

    Directory('store').createSync(recursive: true);
    File('store/icon-1024.png').writeAsBytesSync(png!);
    final capture = Platform.environment['CAPTURE_PATH'];
    if (capture != null) {
      File(capture).writeAsBytesSync(png);
    }
  });
}
