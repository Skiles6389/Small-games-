import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import 'card.dart';

/// A legal Klondike action the UI can highlight or apply.
sealed class KlondikeMove {
  const KlondikeMove();
}

class DrawStockMove extends KlondikeMove {
  const DrawStockMove();
}

class RecycleStockMove extends KlondikeMove {
  const RecycleStockMove();
}

class TransferMove extends KlondikeMove {
  const TransferMove({
    required this.from,
    required this.count,
    required this.to,
  });

  final CardRef from;
  final int count;
  final CardRef to;
}

/// Pure Klondike rules + state. No Flutter.
class KlondikeGame {
  KlondikeGame({
    required List<PlayingCard> stock,
    required List<PlayingCard> waste,
    required List<List<PlayingCard>> foundations,
    required List<List<PlayingCard>> tableau,
    this.drawMode = DrawMode.one,
    this.score = 0,
    this.moves = 0,
    this.seconds = 0,
    this.hintsUsed = 0,
    this.seed,
    this.dailyKey,
    this.recycles = 0,
  }) : stock = List<PlayingCard>.from(stock),
       waste = List<PlayingCard>.from(waste),
       foundations = [
         for (final f in foundations) [for (final c in f) c.copy()],
       ],
       tableau = [
         for (final t in tableau) [for (final c in t) c.copy()],
       ];

  static const gameId = 'solitaire';
  static const foundationCount = 4;
  static const tableauCount = 7;

  final List<PlayingCard> stock;
  final List<PlayingCard> waste;
  final List<List<PlayingCard>> foundations;
  final List<List<PlayingCard>> tableau;

  DrawMode drawMode;
  int score;
  int moves;
  int seconds;
  int hintsUsed;
  int recycles;

  final int? seed;
  final String? dailyKey;

  bool get isDaily => dailyKey != null;

  bool get isWon =>
      foundations.every((f) => f.length == 13);

  /// Every tableau card is face up (and stock is empty or already drawn).
  bool get allFaceUp {
    for (final pile in tableau) {
      for (final c in pile) {
        if (!c.faceUp) return false;
      }
    }
    return true;
  }

  /// Auto-complete is offered once every hidden card is gone.
  bool get canAutoComplete => !isWon && allFaceUp;

  List<PlayingCard> pileAt(CardRef ref) {
    switch (ref.kind) {
      case PileKind.stock:
        return stock;
      case PileKind.waste:
        return waste;
      case PileKind.foundation:
        return foundations[ref.pileIndex];
      case PileKind.tableau:
        return tableau[ref.pileIndex];
    }
  }

  /// A fresh shuffled deal.
  factory KlondikeGame.deal({
    int? seed,
    DrawMode drawMode = DrawMode.one,
    String? dailyKey,
  }) {
    final s = seed ?? _randomSeed();
    final deck = _orderedDeck();
    SeededRandom(s).shuffle(deck);
    return KlondikeGame._fromShuffled(
      deck,
      seed: s,
      drawMode: drawMode,
      dailyKey: dailyKey,
    );
  }

  /// Today's daily deal. Same seed for every player on [today].
  ///
  /// Pass a [seed] from [findWinnableDailySeed] (in solver.dart) when you
  /// want a greedy-verified deal; otherwise the plain date seed is used
  /// (not guaranteed winnable — see solver.dart).
  factory KlondikeGame.daily(
    DateTime today, {
    DrawMode drawMode = DrawMode.one,
    int? seed,
  }) {
    final key = DailyPuzzle.dateKey(today);
    final s = seed ?? DailyPuzzle.seedFor(gameId, today);
    return KlondikeGame.deal(seed: s, drawMode: drawMode, dailyKey: key);
  }

  factory KlondikeGame._fromShuffled(
    List<PlayingCard> deck, {
    required int seed,
    required DrawMode drawMode,
    String? dailyKey,
  }) {
    assert(deck.length == 52);
    final tableau = <List<PlayingCard>>[];
    var i = 0;
    for (var col = 0; col < tableauCount; col++) {
      final pile = <PlayingCard>[];
      for (var n = 0; n <= col; n++) {
        final card = deck[i++];
        card.faceUp = n == col;
        pile.add(card);
      }
      tableau.add(pile);
    }
    final stock = [
      for (; i < deck.length; i++) deck[i]..faceUp = false,
    ];
    return KlondikeGame(
      stock: stock,
      waste: [],
      foundations: List.generate(foundationCount, (_) => <PlayingCard>[]),
      tableau: tableau,
      drawMode: drawMode,
      seed: seed,
      dailyKey: dailyKey,
    );
  }

  static int _randomSeed() =>
      math.Random().nextInt(0x7FFFFFFF) ^ DateTime.now().microsecondsSinceEpoch;

  static List<PlayingCard> _orderedDeck() => [
    for (final suit in Suit.values)
      for (var r = 1; r <= 13; r++) PlayingCard(suit, Rank(r)),
  ];

  KlondikeGame copy() => KlondikeGame(
    stock: [for (final c in stock) c.copy()],
    waste: [for (final c in waste) c.copy()],
    foundations: foundations,
    tableau: tableau,
    drawMode: drawMode,
    score: score,
    moves: moves,
    seconds: seconds,
    hintsUsed: hintsUsed,
    seed: seed,
    dailyKey: dailyKey,
    recycles: recycles,
  );

  Map<String, dynamic> toJson() => {
    'stock': [for (final c in stock) c.toJson()],
    'waste': [for (final c in waste) c.toJson()],
    'foundations': [
      for (final f in foundations) [for (final c in f) c.toJson()],
    ],
    'tableau': [
      for (final t in tableau) [for (final c in t) c.toJson()],
    ],
    'drawMode': drawMode.name,
    'score': score,
    'moves': moves,
    'seconds': seconds,
    'hintsUsed': hintsUsed,
    'seed': seed,
    'dailyKey': dailyKey,
    'recycles': recycles,
  };

  static KlondikeGame? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final stockRaw = json['stock'];
    final wasteRaw = json['waste'];
    final foundationsRaw = json['foundations'];
    final tableauRaw = json['tableau'];
    if (stockRaw is! List ||
        wasteRaw is! List ||
        foundationsRaw is! List ||
        tableauRaw is! List) {
      return null;
    }
    PlayingCard card(Object? raw) =>
        PlayingCard.fromJson(Map<String, dynamic>.from(raw as Map));
    return KlondikeGame(
      stock: [for (final c in stockRaw) card(c)],
      waste: [for (final c in wasteRaw) card(c)],
      foundations: [
        for (final f in foundationsRaw)
          [for (final c in (f as List)) card(c)],
      ],
      tableau: [
        for (final t in tableauRaw) [for (final c in (t as List)) card(c)],
      ],
      drawMode: DrawMode.tryParse(json['drawMode'] as String?) ?? DrawMode.one,
      score: json['score'] as int? ?? 0,
      moves: json['moves'] as int? ?? 0,
      seconds: json['seconds'] as int? ?? 0,
      hintsUsed: json['hintsUsed'] as int? ?? 0,
      seed: json['seed'] as int?,
      dailyKey: json['dailyKey'] as String?,
      recycles: json['recycles'] as int? ?? 0,
    );
  }

  // ---- Rules helpers ------------------------------------------------------

  bool canPlaceOnFoundation(PlayingCard card, int foundationIndex) {
    final pile = foundations[foundationIndex];
    if (pile.isEmpty) return card.rank == Rank.ace;
    final top = pile.last;
    return top.suit == card.suit && card.rank == top.rank + 1;
  }

  int? foundationIndexFor(PlayingCard card) {
    for (var i = 0; i < foundations.length; i++) {
      if (canPlaceOnFoundation(card, i)) return i;
    }
    return null;
  }

  bool canPlaceOnTableau(PlayingCard card, int tableauIndex) {
    final pile = tableau[tableauIndex];
    if (pile.isEmpty) return card.rank == Rank.king;
    final top = pile.last;
    if (!top.faceUp) return false;
    return top.isRed != card.isRed && card.rank == top.rank - 1;
  }

  /// How many face-up cards from [cardIndex] form a valid descending run.
  int runLength(int tableauIndex, int cardIndex) {
    final pile = tableau[tableauIndex];
    if (cardIndex < 0 || cardIndex >= pile.length) return 0;
    if (!pile[cardIndex].faceUp) return 0;
    var len = 1;
    for (var i = cardIndex; i < pile.length - 1; i++) {
      final a = pile[i];
      final b = pile[i + 1];
      if (!b.faceUp) return 0;
      if (a.isRed == b.isRed || b.rank != a.rank - 1) return len;
      len++;
    }
    return len;
  }

  // ---- Mutations ----------------------------------------------------------

  bool drawFromStock() {
    if (stock.isEmpty) return false;
    final n = math.min(drawMode.count, stock.length);
    for (var i = 0; i < n; i++) {
      final card = stock.removeLast()..faceUp = true;
      waste.add(card);
    }
    moves++;
    return true;
  }

  bool recycleWaste() {
    if (stock.isNotEmpty || waste.isEmpty) return false;
    while (waste.isNotEmpty) {
      stock.add(waste.removeLast()..faceUp = false);
    }
    recycles++;
    moves++;
    // Microsoft-style recycle penalty.
    score = math.max(0, score - (drawMode == DrawMode.one ? 100 : 20));
    return true;
  }

  /// Tap the stock pile: draw, or recycle when empty.
  bool tapStock() {
    if (stock.isNotEmpty) return drawFromStock();
    return recycleWaste();
  }

  bool transfer(CardRef from, int count, CardRef to) {
    if (count <= 0) return false;
    if (!_canTransfer(from, count, to)) return false;

    final source = pileAt(from);
    final start = source.length - count;
    // Waste / foundation only ever move the top card.
    if (from.kind == PileKind.waste || from.kind == PileKind.foundation) {
      if (count != 1 || start != source.length - 1) return false;
    }
    if (from.kind == PileKind.tableau) {
      if (from.cardIndex != start) return false;
      if (runLength(from.pileIndex, from.cardIndex) < count) return false;
    }

    final moving = source.sublist(start);
    source.removeRange(start, source.length);

    // Flip newly exposed tableau card.
    var flipped = false;
    if (from.kind == PileKind.tableau && source.isNotEmpty && !source.last.faceUp) {
      source.last.faceUp = true;
      flipped = true;
      score += 5;
    }

    final dest = pileAt(to);
    dest.addAll(moving);

    _scoreTransfer(from, to, flipped: flipped);
    moves++;
    return true;
  }

  void _scoreTransfer(CardRef from, CardRef to, {required bool flipped}) {
    if (to.kind == PileKind.foundation) {
      score += 10;
    } else if (from.kind == PileKind.waste && to.kind == PileKind.tableau) {
      score += 5;
    } else if (from.kind == PileKind.foundation && to.kind == PileKind.tableau) {
      score = math.max(0, score - 15);
    }
    // [flipped] already scored above.
  }

  bool _canTransfer(CardRef from, int count, CardRef to) {
    final source = pileAt(from);
    if (source.isEmpty || count > source.length) return false;
    final moving = source[source.length - count];

    switch (to.kind) {
      case PileKind.foundation:
        if (count != 1) return false;
        return canPlaceOnFoundation(moving, to.pileIndex);
      case PileKind.tableau:
        return canPlaceOnTableau(moving, to.pileIndex);
      case PileKind.stock:
      case PileKind.waste:
        return false;
    }
  }

  /// Best single destination for a tapped card/run (foundation first).
  CardRef? bestDestination(CardRef from, int count) {
    final source = pileAt(from);
    if (source.isEmpty || count > source.length) return null;
    final moving = source[source.length - count];

    if (count == 1) {
      final fi = foundationIndexFor(moving);
      if (fi != null) {
        return CardRef(PileKind.foundation, pileIndex: fi);
      }
    }
    for (var t = 0; t < tableau.length; t++) {
      if (from.kind == PileKind.tableau && from.pileIndex == t) continue;
      if (canPlaceOnTableau(moving, t)) {
        return CardRef(PileKind.tableau, pileIndex: t);
      }
    }
    return null;
  }

  /// Apply the first useful auto-move to a foundation (for auto-complete).
  bool autoMoveToFoundation() {
    // Waste top.
    if (waste.isNotEmpty) {
      final card = waste.last;
      final fi = foundationIndexFor(card);
      if (fi != null) {
        return transfer(
          CardRef(PileKind.waste, cardIndex: waste.length - 1),
          1,
          CardRef(PileKind.foundation, pileIndex: fi),
        );
      }
    }
    // Tableau tops.
    for (var t = 0; t < tableau.length; t++) {
      final pile = tableau[t];
      if (pile.isEmpty || !pile.last.faceUp) continue;
      final fi = foundationIndexFor(pile.last);
      if (fi != null) {
        return transfer(
          CardRef(PileKind.tableau, pileIndex: t, cardIndex: pile.length - 1),
          1,
          CardRef(PileKind.foundation, pileIndex: fi),
        );
      }
    }
    return false;
  }

  /// Enumerate every currently legal move (for hints / solver).
  List<KlondikeMove> legalMoves() {
    final moves = <KlondikeMove>[];

    if (stock.isNotEmpty) {
      moves.add(const DrawStockMove());
    } else if (waste.isNotEmpty) {
      moves.add(const RecycleStockMove());
    }

    void tryTransfer(CardRef from, int count) {
      final dest = bestDestination(from, count);
      // bestDestination prefers foundation; also add other tableau options.
      final source = pileAt(from);
      if (source.isEmpty || count > source.length) return;
      final moving = source[source.length - count];
      if (count == 1) {
        for (var f = 0; f < foundations.length; f++) {
          if (canPlaceOnFoundation(moving, f)) {
            moves.add(
              TransferMove(
                from: from,
                count: 1,
                to: CardRef(PileKind.foundation, pileIndex: f),
              ),
            );
          }
        }
      }
      for (var t = 0; t < tableau.length; t++) {
        if (from.kind == PileKind.tableau && from.pileIndex == t) continue;
        if (canPlaceOnTableau(moving, t)) {
          moves.add(
            TransferMove(
              from: from,
              count: count,
              to: CardRef(PileKind.tableau, pileIndex: t),
            ),
          );
        }
      }
      // Silence unused when dest is only used for priority elsewhere.
      assert(dest == null || true);
    }

    if (waste.isNotEmpty) {
      tryTransfer(CardRef(PileKind.waste, cardIndex: waste.length - 1), 1);
    }

    for (var t = 0; t < tableau.length; t++) {
      final pile = tableau[t];
      for (var i = 0; i < pile.length; i++) {
        if (!pile[i].faceUp) continue;
        final len = runLength(t, i);
        if (len == 0) continue;
        // Only move the full run from this face-up start (standard).
        if (i + len != pile.length) continue;
        tryTransfer(
          CardRef(PileKind.tableau, pileIndex: t, cardIndex: i),
          len,
        );
      }
    }

    // Rare: foundation back to tableau (allowed, scored negatively).
    for (var f = 0; f < foundations.length; f++) {
      final pile = foundations[f];
      if (pile.isEmpty) continue;
      tryTransfer(
        CardRef(PileKind.foundation, pileIndex: f, cardIndex: pile.length - 1),
        1,
      );
    }

    return moves;
  }

  /// A single suggested move, preferring foundation builds and revealing.
  KlondikeMove? hint() {
    final all = legalMoves();
    if (all.isEmpty) return null;

    TransferMove? foundationMove;
    TransferMove? revealMove;
    TransferMove? otherTransfer;
    KlondikeMove? draw;

    for (final m in all) {
      switch (m) {
        case DrawStockMove():
        case RecycleStockMove():
          draw ??= m;
        case TransferMove(:final from, :final to, :final count):
          if (to.kind == PileKind.foundation) {
            foundationMove ??= m;
          } else if (from.kind == PileKind.tableau) {
            final pile = tableau[from.pileIndex];
            final under = from.cardIndex - 1;
            final reveals =
                under >= 0 && under < pile.length && !pile[under].faceUp;
            // Emptying a pile also "reveals" space for a king.
            final clears = from.cardIndex == 0 && count == pile.length;
            if (reveals || clears) {
              revealMove ??= m;
            } else {
              otherTransfer ??= m;
            }
          } else {
            otherTransfer ??= m;
          }
      }
    }
    return foundationMove ?? revealMove ?? otherTransfer ?? draw;
  }

  bool applyMove(KlondikeMove move) {
    switch (move) {
      case DrawStockMove():
        return drawFromStock();
      case RecycleStockMove():
        return recycleWaste();
      case TransferMove(:final from, :final count, :final to):
        return transfer(from, count, to);
    }
  }
}

