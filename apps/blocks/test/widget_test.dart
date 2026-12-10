import 'package:blocks/app.dart';
import 'package:blocks/branding.dart';
import 'package:blocks/game/block_game.dart';
import 'package:blocks/theme/neon_arcade.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

void usePhoneScreen(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<GameServices> returningPlayer({KeyValueStore? store}) async {
  final services = GameServices.inMemory(
    gameId: BlockGame.gameId,
    store: store,
    ownSettings: true,
    themes: blocksThemes,
  );
  await services.settings.setTutorialSeen(true);
  return services;
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Jelly idle breath repeats forever, so settle with a short cap.
Future<void> settleBriefly(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('home screen shows the title and Play / New game', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await tester.pumpWidget(BlocksApp(services: services));
    await settleBriefly(tester);

    expect(find.text(gameTitle.toUpperCase()), findsWidgets);
    expect(find.textContaining('Best'), findsOneWidget);
    expect(find.text('New game'), findsOneWidget);
    expect(find.byTooltip('Statistics'), findsOneWidget);

    await closeApp(tester);
  });

  testWidgets('New game opens the board with a score of zero', (tester) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await tester.pumpWidget(BlocksApp(services: services));
    await settleBriefly(tester);

    await tester.ensureVisible(find.text('New game'));
    await tester.tap(find.text('New game'));
    await settleBriefly(tester);

    // Score chips label themselves in capitals.
    expect(find.text('SCORE'), findsOneWidget);
    expect(find.text('0'), findsWidgets);

    await closeApp(tester);
  });
}
