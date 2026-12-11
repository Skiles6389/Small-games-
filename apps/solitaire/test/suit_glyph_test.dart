import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solitaire/engine/card.dart';
import 'package:solitaire/theme/vintage_casino.dart';
import 'package:solitaire/widgets/playing_card_view.dart';
import 'package:solitaire/widgets/solitaire_mark.dart';
import 'package:solitaire/widgets/suit_glyph.dart';

void main() {
  testWidgets('all four suit glyphs paint', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              for (final suit in Suit.values)
                SuitGlyph(suit: suit, size: 48),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(SuitGlyph), findsNWidgets(4));
  });

  testWidgets('cards and mark use SuitGlyph not font suits', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: VintageCasino.feltDeep,
          body: Column(
            children: [
              const SolitaireMark(size: 80),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final suit in Suit.values)
                    PlayingCardView(
                      card: PlayingCard(suit, Rank.ace, faceUp: true),
                      width: 56,
                    ),
                ],
              ),
              EmptyPileSlot(width: 56, suit: Suit.clubs),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    // Mark + 4 card centers + 4 card top corners + 4 bottom corners + 1 empty = 14
    expect(find.byType(SuitGlyph), findsWidgets);
    expect(find.text('♠'), findsNothing);
    expect(find.text('♣'), findsNothing);
    expect(find.text('♥'), findsNothing);
    expect(find.text('♦'), findsNothing);
  });

  test('suit paths are non-empty for every suit', () {
    for (final suit in Suit.values) {
      final path = SuitPaths.pathFor(suit, const Size(100, 100));
      expect(path.getBounds().width, greaterThan(10));
      expect(path.getBounds().height, greaterThan(10));
    }
  });
}
