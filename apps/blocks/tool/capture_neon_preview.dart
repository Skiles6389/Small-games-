/// One-off: capture a Neon Arcade game-screen PNG for review artifacts.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:blocks/game/block_game.dart';
import 'package:blocks/game/game_controller.dart';
import 'package:blocks/theme/neon_arcade.dart';
import 'package:blocks/theme/neon_backdrop.dart';
import 'package:blocks/widgets/block_board_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => AmbientMotion.enabled = false);

  testWidgets('capture neon arcade mock game frame', (tester) async {
    print('start');
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final services = GameServices.inMemory(
      gameId: BlockGame.gameId,
      ownSettings: true,
      themes: blocksThemes,
    );
    await services.settings.setTutorialSeen(true);
    print('services ready');
    final controller = await GameController.newGame(services, seed: 42);
    print('controller ready');
    final loader = FontLoader('Orbitron')
      ..addFont(rootBundle.load('assets/fonts/Orbitron-Variable.ttf'));
    await loader.load();

    final colors = NeonArcade.colors;

    await tester.pumpWidget(
      GameServicesScope(
        services: services,
        child: MaterialApp(
          theme: CalmTheme.of(neonArcadeTheme),
          home: Scaffold(
            backgroundColor: colors.background,
            body: RepaintBoundary(
              key: const ValueKey('neon-preview'),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const NeonArcadeBackdrop(),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(
                            'BLOCK DROP',
                            style: NeonArcade.display(fontSize: 22),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _FakeScore(
                                  label: 'SCORE',
                                  value: '1280',
                                  hot: true,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: _FakeScore(label: 'BEST', value: '4200'),
                              ),
                              const SizedBox(width: 10),
                              const _FakeScore(
                                label: 'COMBO',
                                value: '×3',
                                accent: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: BlockBoardView(
                              controller: controller,
                              playable: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    print('pumped');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    print('settled, capturing');

    final boundary = tester.renderObject(
      find.byKey(const ValueKey('neon-preview')),
    ) as RenderRepaintBoundary;
    late ui.Image image;
    late List<int> png;
    await tester.runAsync(() async {
      image = await boundary.toImage(pixelRatio: 1);
      print('toImage done ${image.width}x${image.height}');
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      png = bytes!.buffer.asUint8List();
    });

    final out = File('/opt/cursor/artifacts/block-drop-neon-game.png');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(png);
    print('wrote ${out.path} (${out.lengthSync()} bytes)');
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(seconds: 30)));
}

class _FakeScore extends StatelessWidget {
  const _FakeScore({
    required this.label,
    required this.value,
    this.hot = false,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool hot;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final color = accent
        ? NeonArcade.cyan
        : (hot ? NeonArcade.hotPink : NeonArcade.text);
    return Transform(
      transform: Matrix4.skewX(-0.08),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: NeonArcade.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: hot || accent
                ? NeonArcade.hotPink
                : NeonArcade.violet.withValues(alpha: 0.7),
          ),
          boxShadow: [
            BoxShadow(
              color: NeonArcade.hotPink.withValues(alpha: 0.3),
              blurRadius: 10,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: NeonArcade.display(
                fontSize: 9,
                color: NeonArcade.textMuted,
                shadows: const [],
              ),
            ),
            Text(
              value,
              style: NeonArcade.display(
                fontSize: hot ? 20 : 16,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
