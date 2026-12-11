import 'package:material_ui/material_ui.dart';

import '../engine/card.dart';
import '../engine/klondike.dart';
import '../game/game_controller.dart';
import 'playing_card_view.dart';

/// Portrait Klondike layout: stock/waste + foundations, then seven columns.
class KlondikeTable extends StatelessWidget {
  const KlondikeTable({
    super.key,
    required this.controller,
    required this.cardWidth,
  });

  final GameController controller;
  final double cardWidth;

  KlondikeGame get game => controller.game;

  double get _fan => cardWidth * 0.28;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = cardWidth;
        final gap = (constraints.maxWidth - width * 7) / 8;
        final sidePad = gap.clamp(4.0, 16.0);

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePad),
          child: Column(
            children: [
              _TopRow(
                controller: controller,
                cardWidth: width,
                gap: gap.clamp(4.0, 12.0),
              ),
              SizedBox(height: gap.clamp(10.0, 22.0)),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var t = 0; t < 7; t++) ...[
                      if (t > 0) SizedBox(width: gap.clamp(4.0, 12.0)),
                      Expanded(
                        child: _TableauColumn(
                          controller: controller,
                          index: t,
                          cardWidth: width,
                          fan: _fan,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.controller,
    required this.cardWidth,
    required this.gap,
  });

  final GameController controller;
  final double cardWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StockPile(controller: controller, cardWidth: cardWidth),
        SizedBox(width: gap),
        _WastePile(controller: controller, cardWidth: cardWidth),
        const Spacer(),
        for (var f = 0; f < 4; f++) ...[
          if (f > 0) SizedBox(width: gap),
          _FoundationPile(
            controller: controller,
            index: f,
            cardWidth: cardWidth,
          ),
        ],
      ],
    );
  }
}

bool _hintTouches(KlondikeMove? hint, CardRef ref) {
  if (hint == null) return false;
  switch (hint) {
    case DrawStockMove():
    case RecycleStockMove():
      return ref.kind == PileKind.stock;
    case TransferMove(:final from, :final to):
      return (from.kind == ref.kind && from.pileIndex == ref.pileIndex) ||
          (to.kind == ref.kind && to.pileIndex == ref.pileIndex);
  }
}

bool _isSelected(GameController c, CardRef ref) {
  final sel = c.selection;
  if (sel == null) return false;
  return sel.ref.kind == ref.kind &&
      sel.ref.pileIndex == ref.pileIndex &&
      sel.ref.cardIndex == ref.cardIndex;
}

class _StockPile extends StatelessWidget {
  const _StockPile({required this.controller, required this.cardWidth});

  final GameController controller;
  final double cardWidth;

  @override
  Widget build(BuildContext context) {
    final game = controller.game;
    final ref = const CardRef(PileKind.stock);
    final highlighted = _hintTouches(controller.highlightedHint, ref);

    final Widget child = game.stock.isEmpty
        ? EmptyPileSlot(
            width: cardWidth,
            label: game.waste.isEmpty ? null : '↺',
            highlighted: highlighted,
          )
        : PlayingCardView(
            card: game.stock.last.copy()..faceUp = false,
            width: cardWidth,
            highlighted: highlighted,
          );

    return GestureDetector(
      key: const ValueKey('pile-stock'),
      onTap: () => controller.tapCard(ref),
      child: child,
    );
  }
}

class _WastePile extends StatelessWidget {
  const _WastePile({required this.controller, required this.cardWidth});

  final GameController controller;
  final double cardWidth;

  @override
  Widget build(BuildContext context) {
    final game = controller.game;
    final show = game.drawMode == DrawMode.three ? 3 : 1;
    final cards = game.waste.length <= show
        ? game.waste
        : game.waste.sublist(game.waste.length - show);
    final width = cardWidth + (cards.length > 1 ? cardWidth * 0.28 * (cards.length - 1) : 0);

    return SizedBox(
      width: width,
      height: cardWidth * 1.4,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (cards.isEmpty)
            EmptyPileSlot(width: cardWidth)
          else
            for (var i = 0; i < cards.length; i++)
              Positioned(
                left: i * cardWidth * 0.28,
                child: _DraggableCard(
                  controller: controller,
                  ref: CardRef(
                    PileKind.waste,
                    cardIndex: game.waste.length - cards.length + i,
                  ),
                  count: 1,
                  card: cards[i],
                  cardWidth: cardWidth,
                  enabled: i == cards.length - 1,
                ),
              ),
        ],
      ),
    );
  }
}

class _FoundationPile extends StatelessWidget {
  const _FoundationPile({
    required this.controller,
    required this.index,
    required this.cardWidth,
  });

  final GameController controller;
  final int index;
  final double cardWidth;

  @override
  Widget build(BuildContext context) {
    final pile = controller.game.foundations[index];
    final ref = CardRef(PileKind.foundation, pileIndex: index);
    final highlighted = _hintTouches(controller.highlightedHint, ref);

    return DragTarget<({CardRef from, int count})>(
      key: ValueKey('pile-foundation-$index'),
      onWillAcceptWithDetails: (details) {
        final moving = controller.game.pileAt(details.data.from);
        if (moving.isEmpty || details.data.count != 1) return false;
        return controller.game.canPlaceOnFoundation(
          moving[moving.length - 1],
          index,
        );
      },
      onAcceptWithDetails: (details) {
        controller.dropOn(details.data.from, details.data.count, ref);
      },
      builder: (context, candidate, rejected) {
        final glow = candidate.isNotEmpty || highlighted;
        if (pile.isEmpty) {
          return GestureDetector(
            onTap: () => controller.tapCard(ref),
            child: EmptyPileSlot(
              width: cardWidth,
              label: Suit.values[index].symbol,
              highlighted: glow,
            ),
          );
        }
        return GestureDetector(
          onTap: () => controller.tapCard(
            CardRef(
              PileKind.foundation,
              pileIndex: index,
              cardIndex: pile.length - 1,
            ),
            runCount: 1,
          ),
          child: PlayingCardView(
            card: pile.last,
            width: cardWidth,
            highlighted: glow,
            selected: _isSelected(
              controller,
              CardRef(
                PileKind.foundation,
                pileIndex: index,
                cardIndex: pile.length - 1,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TableauColumn extends StatelessWidget {
  const _TableauColumn({
    required this.controller,
    required this.index,
    required this.cardWidth,
    required this.fan,
  });

  final GameController controller;
  final int index;
  final double cardWidth;
  final double fan;

  @override
  Widget build(BuildContext context) {
    final pile = controller.game.tableau[index];
    final ref = CardRef(PileKind.tableau, pileIndex: index);
    final height = cardWidth * 1.4 +
        (pile.isEmpty ? 0 : fan * (pile.length - 1));

    return DragTarget<({CardRef from, int count})>(
      key: ValueKey('pile-tableau-$index'),
      onWillAcceptWithDetails: (details) {
        final source = controller.game.pileAt(details.data.from);
        if (source.isEmpty || details.data.count > source.length) return false;
        final moving = source[source.length - details.data.count];
        return controller.game.canPlaceOnTableau(moving, index);
      },
      onAcceptWithDetails: (details) {
        controller.dropOn(details.data.from, details.data.count, ref);
      },
      builder: (context, candidate, rejected) {
        final glow = candidate.isNotEmpty ||
            _hintTouches(controller.highlightedHint, ref);
        if (pile.isEmpty) {
          return GestureDetector(
            onTap: () => controller.tapCard(ref),
            child: EmptyPileSlot(
              width: cardWidth,
              highlighted: glow,
            ),
          );
        }
        return SizedBox(
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < pile.length; i++)
                Positioned(
                  top: i * fan,
                  left: 0,
                  right: 0,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: _DraggableCard(
                      controller: controller,
                      ref: CardRef(
                        PileKind.tableau,
                        pileIndex: index,
                        cardIndex: i,
                      ),
                      count: controller.game.runLength(index, i),
                      card: pile[i],
                      cardWidth: cardWidth,
                      enabled: pile[i].faceUp,
                      stackBelow: [
                        for (var j = i + 1; j < pile.length; j++) pile[j],
                      ],
                      fan: fan,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DraggableCard extends StatelessWidget {
  const _DraggableCard({
    required this.controller,
    required this.ref,
    required this.count,
    required this.card,
    required this.cardWidth,
    required this.enabled,
    this.stackBelow = const [],
    this.fan = 0,
  });

  final GameController controller;
  final CardRef ref;
  final int count;
  final PlayingCard card;
  final double cardWidth;
  final bool enabled;
  final List<PlayingCard> stackBelow;
  final double fan;

  @override
  Widget build(BuildContext context) {
    final selected = _isSelected(controller, ref);
    final highlighted = _hintTouches(controller.highlightedHint, ref) &&
        (ref.kind != PileKind.tableau ||
            (controller.highlightedHint is TransferMove &&
                (controller.highlightedHint! as TransferMove).from.cardIndex <=
                    ref.cardIndex));

    final view = PlayingCardView(
      card: card,
      width: cardWidth,
      selected: selected,
      highlighted: highlighted,
    );

    if (!enabled || !card.faceUp) {
      return GestureDetector(
        onTap: enabled ? () => controller.tapCard(ref, runCount: count) : null,
        child: view,
      );
    }

    final payload = (from: ref, count: count <= 0 ? 1 : count);

    return LongPressDraggable<({CardRef from, int count})>(
      data: payload,
      hapticFeedbackOnStart: true,
      feedback: Material(
        color: Colors.transparent,
        child: _DragFeedback(
          cards: [card, ...stackBelow.take((count - 1).clamp(0, 99))],
          cardWidth: cardWidth,
          fan: fan,
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.25, child: view),
      child: GestureDetector(
        onTap: () => controller.tapCard(ref, runCount: count),
        child: view,
      ),
    );
  }
}

class _DragFeedback extends StatelessWidget {
  const _DragFeedback({
    required this.cards,
    required this.cardWidth,
    required this.fan,
  });

  final List<PlayingCard> cards;
  final double cardWidth;
  final double fan;

  @override
  Widget build(BuildContext context) {
    final height = cardWidth * 1.4 + fan * (cards.length - 1).clamp(0, 99);
    return SizedBox(
      width: cardWidth,
      height: height,
      child: Stack(
        children: [
          for (var i = 0; i < cards.length; i++)
            Positioned(
              top: i * fan,
              child: PlayingCardView(card: cards[i], width: cardWidth, selected: true),
            ),
        ],
      ),
    );
  }
}
