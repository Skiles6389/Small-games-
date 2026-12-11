import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solitaire/engine/card.dart';
import 'package:solitaire/engine/klondike.dart';
import 'package:solitaire/game/game_controller.dart';
import 'package:solitaire/screens/game_screen.dart';
import 'package:solitaire/theme/felt_backdrop.dart';
import 'package:solitaire/theme/vintage_casino.dart';
import 'package:solitaire/widgets/klondike_table.dart';
import 'package:solitaire/widgets/playing_card_view.dart';
import 'package:solitaire/widgets/solitaire_mark.dart';

Future<void> _pumpBrief(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
}

void main() {
  testWidgets('card face and back paint', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: VintageCasino.feltDeep,
          body: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlayingCardView(
                  card: PlayingCard(Suit.hearts, Rank.ace, faceUp: true),
                  width: 72,
                ),
                const SizedBox(width: 12),
                PlayingCardView(
                  card: PlayingCard(Suit.spades, Rank.king, faceUp: false),
                  width: 72,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await _pumpBrief(tester);
    expect(find.byType(PlayingCardView), findsNWidgets(2));
  });

  testWidgets('mark and table paint without hanging', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final services = GameServices.inMemory(
      gameId: KlondikeGame.gameId,
      ownSettings: true,
      themes: solitaireThemes,
    );
    await services.settings.setTutorialSeen(true);
    final controller = await GameController.newGame(
      services,
      seed: 42,
      drawMode: DrawMode.one,
    );
    controller.game.tapStock();

    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(VintageCasino.colors),
        home: Scaffold(
          backgroundColor: VintageCasino.feltDeep,
          body: Column(
            children: [
              const SolitaireMark(size: 96),
              Expanded(
                child: KlondikeTable(controller: controller, cardWidth: 48),
              ),
            ],
          ),
        ),
      ),
    );
    await _pumpBrief(tester);
    expect(find.byType(KlondikeTable), findsOneWidget);
    expect(find.byType(SolitaireMark), findsOneWidget);
    controller.dispose();
  });

  testWidgets('game screen opens', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final services = GameServices.inMemory(
      gameId: KlondikeGame.gameId,
      ownSettings: true,
      themes: solitaireThemes,
    );
    final controller = await GameController.newGame(services, seed: 7);
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(VintageCasino.colors, FeltBackdrop.create),
        home: GameServicesScope(
          services: services,
          child: GameScreen(controller: controller),
        ),
      ),
    );
    await _pumpBrief(tester);
    expect(find.byType(KlondikeTable), findsOneWidget);
    expect(find.byKey(const ValueKey('action-undo')), findsOneWidget);
  });
}
