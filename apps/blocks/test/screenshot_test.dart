import 'package:blocks/engine/piece.dart';
import 'package:blocks/theme/neon_arcade.dart';
import 'package:blocks/widgets/block_colors.dart';
import 'package:blocks/widgets/block_mark.dart';
import 'package:blocks/widgets/jelly_brick.dart';
import 'package:blocks/widgets/piece_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpBrief(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
}

void main() {
  testWidgets('jelly brick paints without hanging', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 48,
              height: 48,
              child: JellyBrick(color: Color(0xFFFF6BA8)),
            ),
          ),
        ),
      ),
    );
    await _pumpBrief(tester);
    expect(find.byType(JellyBrick), findsOneWidget);
  });

  testWidgets('home mark and tray pieces look like jelly', (tester) async {
    const colors = NeonArcade.colors;
    final palette = BlockPalette.ofTheme(colors);
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(colors),
        home: Scaffold(
          backgroundColor: colors.background,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BlockMark(size: 120),
                const SizedBox(height: 24),
                PieceView(
                  piece: PieceCatalog.byId['t4_0']!,
                  cellSize: 28,
                  palette: palette,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await _pumpBrief(tester);
    expect(find.byType(JellyBrick), findsWidgets);
  });
}
