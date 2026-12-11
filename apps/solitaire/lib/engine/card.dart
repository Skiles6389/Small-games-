/// One of the four French suits.
enum Suit {
  clubs,
  diamonds,
  hearts,
  spades;

  bool get isRed => this == diamonds || this == hearts;

  bool get isBlack => !isRed;

  String get symbol => switch (this) {
    Suit.clubs => '♣',
    Suit.diamonds => '♦',
    Suit.hearts => '♥',
    Suit.spades => '♠',
  };

  String get letter => switch (this) {
    Suit.clubs => 'C',
    Suit.diamonds => 'D',
    Suit.hearts => 'H',
    Suit.spades => 'S',
  };
}

/// Ace = 1 … King = 13.
extension type const Rank(int value) implements int {
  static const ace = Rank(1);
  static const two = Rank(2);
  static const three = Rank(3);
  static const four = Rank(4);
  static const five = Rank(5);
  static const six = Rank(6);
  static const seven = Rank(7);
  static const eight = Rank(8);
  static const nine = Rank(9);
  static const ten = Rank(10);
  static const jack = Rank(11);
  static const queen = Rank(12);
  static const king = Rank(13);

  String get label => switch (value) {
    1 => 'A',
    11 => 'J',
    12 => 'Q',
    13 => 'K',
    _ => '$value',
  };

  bool get isValid => value >= 1 && value <= 13;
}

/// A single playing card. Identity is suit + rank; [faceUp] is table state.
class PlayingCard {
  PlayingCard(this.suit, this.rank, {this.faceUp = false})
    : assert(rank.isValid);

  final Suit suit;
  final Rank rank;
  bool faceUp;

  bool get isRed => suit.isRed;
  bool get isBlack => suit.isBlack;

  /// Unique id among the 52 cards (0–51), stable across faceUp.
  int get id => suit.index * 13 + (rank - 1);

  PlayingCard copy() => PlayingCard(suit, rank, faceUp: faceUp);

  Map<String, dynamic> toJson() => {
    's': suit.index,
    'r': rank.value,
    'u': faceUp,
  };

  static PlayingCard fromJson(Map<String, dynamic> json) => PlayingCard(
    Suit.values[json['s'] as int],
    Rank(json['r'] as int),
    faceUp: json['u'] as bool? ?? false,
  );

  @override
  String toString() => '${rank.label}${suit.letter}${faceUp ? '' : '↓'}';

  @override
  bool operator ==(Object other) =>
      other is PlayingCard && other.suit == suit && other.rank == rank;

  @override
  int get hashCode => id;
}

/// Where a card (or run) sits on the Klondike table.
enum PileKind { stock, waste, foundation, tableau }

/// A handle to one card or a face-up run starting at [index] in a pile.
class CardRef {
  const CardRef(this.kind, {this.pileIndex = 0, this.cardIndex = 0});

  final PileKind kind;

  /// Foundation 0–3 or tableau 0–6. Ignored for stock / waste.
  final int pileIndex;

  /// Index within that pile (0 = bottom). For waste, the movable card is
  /// always the top; [cardIndex] still names it for hints.
  final int cardIndex;
}

/// Draw one or three from the stock.
enum DrawMode {
  one,
  three;

  String get label => this == DrawMode.one ? 'Draw 1' : 'Draw 3';

  int get count => this == DrawMode.one ? 1 : 3;

  static DrawMode? tryParse(String? raw) {
    if (raw == 'one') return DrawMode.one;
    if (raw == 'three') return DrawMode.three;
    return null;
  }
}
