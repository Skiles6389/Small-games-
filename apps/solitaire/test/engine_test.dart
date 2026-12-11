import 'package:flutter_test/flutter_test.dart';
import 'package:solitaire/engine/card.dart';
import 'package:solitaire/engine/klondike.dart';
import 'package:solitaire/engine/solver.dart';

void main() {
  group('KlondikeGame deal', () {
    test('52 cards, classic layout', () {
      final game = KlondikeGame.deal(seed: 42);
      expect(game.tableau.length, 7);
      for (var i = 0; i < 7; i++) {
        expect(game.tableau[i].length, i + 1);
        expect(game.tableau[i].last.faceUp, isTrue);
        for (var j = 0; j < i; j++) {
          expect(game.tableau[i][j].faceUp, isFalse);
        }
      }
      expect(game.stock.length, 24);
      expect(game.waste, isEmpty);
      expect(game.foundations.every((f) => f.isEmpty), isTrue);
      expect(game.seed, 42);
    });

    test('same seed deals the same cards', () {
      final a = KlondikeGame.deal(seed: 99);
      final b = KlondikeGame.deal(seed: 99);
      expect(
        [for (final p in a.tableau) for (final c in p) c.id],
        [for (final p in b.tableau) for (final c in p) c.id],
      );
      expect(
        [for (final c in a.stock) c.id],
        [for (final c in b.stock) c.id],
      );
    });

    test('json round-trip', () {
      final game = KlondikeGame.deal(seed: 7, drawMode: DrawMode.three);
      game.tapStock();
      game.seconds = 12;
      game.score = 15;
      final loaded = KlondikeGame.fromJson(game.toJson())!;
      expect(loaded.seed, 7);
      expect(loaded.drawMode, DrawMode.three);
      expect(loaded.waste.length, 3);
      expect(loaded.seconds, 12);
      expect(loaded.score, 15);
    });
  });

  group('moves', () {
    test('draw 1 and recycle', () {
      final game = KlondikeGame.deal(seed: 1, drawMode: DrawMode.one);
      final stockBefore = game.stock.length;
      expect(game.drawFromStock(), isTrue);
      expect(game.waste.length, 1);
      expect(game.stock.length, stockBefore - 1);
      while (game.stock.isNotEmpty) {
        game.drawFromStock();
      }
      expect(game.recycleWaste(), isTrue);
      expect(game.waste, isEmpty);
      expect(game.stock.length, stockBefore);
    });

    test('ace can go to foundation', () {
      final game = KlondikeGame.deal(seed: 1);
      // Find an ace that is playable (face up top or waste).
      PlayingCard? ace;
      CardRef? from;
      for (var t = 0; t < 7; t++) {
        final pile = game.tableau[t];
        if (pile.isNotEmpty && pile.last.faceUp && pile.last.rank == Rank.ace) {
          ace = pile.last;
          from = CardRef(
            PileKind.tableau,
            pileIndex: t,
            cardIndex: pile.length - 1,
          );
          break;
        }
      }
      if (ace == null) {
        // Draw until an ace appears or stock empties a few times.
        for (var i = 0; i < 40 && ace == null; i++) {
          if (game.stock.isEmpty) game.recycleWaste();
          if (game.stock.isEmpty) break;
          game.drawFromStock();
          if (game.waste.isNotEmpty && game.waste.last.rank == Rank.ace) {
            ace = game.waste.last;
            from = CardRef(PileKind.waste, cardIndex: game.waste.length - 1);
          }
        }
      }
      expect(ace, isNotNull, reason: 'seed 1 should expose an ace quickly');
      final fi = game.foundationIndexFor(ace!)!;
      expect(
        game.transfer(from!, 1, CardRef(PileKind.foundation, pileIndex: fi)),
        isTrue,
      );
      expect(game.foundations[fi].single.rank, Rank.ace);
      expect(game.score, greaterThanOrEqualTo(10));
    });

    test('hint returns something on a fresh deal', () {
      final game = KlondikeGame.deal(seed: 3);
      // Fresh deals almost always have a draw or a foundation/tableau move.
      expect(game.legalMoves(), isNotEmpty);
      expect(game.hint(), isNotNull);
    });
  });

  group('daily / solver', () {
    test('daily uses a stable date key', () {
      final day = DateTime.utc(2026, 12, 11);
      final a = KlondikeGame.daily(day, seed: 123);
      final b = KlondikeGame.daily(day, seed: 123);
      expect(a.dailyKey, '2026-12-11');
      expect(a.seed, b.seed);
      expect(a.isDaily, isTrue);
    });

    test('findWinnableDailySeed returns a seed or null', () {
      final seed = findWinnableDailySeed(1000, attempts: 5);
      if (seed != null) {
        expect(isGreedyWinnable(KlondikeGame.deal(seed: seed)), isTrue);
      }
    });
  });

  group('auto-complete', () {
    test('canAutoComplete when all face up', () {
      final game = KlondikeGame.deal(seed: 2);
      expect(game.canAutoComplete, isFalse);
      for (final pile in game.tableau) {
        for (final c in pile) {
          c.faceUp = true;
        }
      }
      expect(game.allFaceUp, isTrue);
      expect(game.canAutoComplete, isTrue);
    });
  });
}
