import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minesweeper/app.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/widgets/naval_art.dart';

/// Writes an iPhone-sized PNG of the home screen when CAPTURE_PATH is set.
/// Skipped in CI so it does not fail the suite.
void main() {
  testWidgets('capture the home screen', (tester) async {
    final path = Platform.environment['CAPTURE_PATH'];
    if (path == null) return;

    tester.view.physicalSize = const Size(440, 956) * 3;
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    NavalMotion.ambient = false;
    final services = GameServices.inMemory(
      gameId: MineBoardGenerator.gameId,
      ownSettings: true,
      themes: CalmThemes.caribbean,
    );
    await services.settings.setTutorialSeen(true);

    await tester.pumpWidget(
      RepaintBoundary(
        child: MinefieldApp(
          services: services,
          clock: () => DateTime(2026, 12, 10),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    final png = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return bytes!.buffer.asUint8List();
    });
    File(path).writeAsBytesSync(png!);
  });
}
