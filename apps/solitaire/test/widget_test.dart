import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solitaire/app.dart';
import 'package:solitaire/branding.dart';
import 'package:solitaire/engine/klondike.dart';
import 'package:solitaire/theme/vintage_casino.dart';

void usePhoneScreen(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<GameServices> returningPlayer({KeyValueStore? store}) async {
  final services = GameServices.inMemory(
    gameId: KlondikeGame.gameId,
    store: store,
    ownSettings: true,
    themes: solitaireThemes,
  );
  await services.settings.setTutorialSeen(true);
  return services;
}

Future<void> settleBriefly(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('home screen shows Solitaire branding', (tester) async {
    usePhoneScreen(tester);
    final services = await returningPlayer();
    await tester.pumpWidget(
      SolitaireApp(
        services: services,
        clock: () => DateTime(2026, 12, 11),
        introBuilder: (app) => app,
      ),
    );
    await settleBriefly(tester);

    expect(find.text(gameTitle.toUpperCase()), findsWidgets);
    expect(find.text('Daily Deal'), findsOneWidget);
    expect(find.text('New game'), findsOneWidget);
  });

  testWidgets('vintage casino theme is first', (tester) async {
    expect(solitaireThemes.first.id, 'vintage_casino');
    expect(VintageCasino.feltDeep, const Color(0xFF0A2A20));
    expect(VintageCasino.gold, const Color(0xFFD4AF37));
  });
}
