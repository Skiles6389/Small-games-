import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/card.dart';
import '../theme/vintage_casino.dart';
import '../widgets/solitaire_mark.dart';
import '../widgets/suit_glyph.dart';

/// The "How to play" cards. Shown on first launch and from Settings.
const List<TutorialPage> solitaireTutorialPages = [
  TutorialPage(
    title: 'Build the foundations',
    body:
        'Move cards onto the four foundation piles by suit, Ace to King. '
        'Clear the table to win.',
    illustration: SolitaireMark(size: 120),
  ),
  TutorialPage(
    title: 'Tableau runs',
    body:
        'Stack cards in alternating colors, King down to Ace. Drag a run, '
        'or tap a card to send it to the best spot automatically.',
    illustration: _RunPicture(),
  ),
  TutorialPage(
    title: 'Draw 1 or Draw 3',
    body:
        'Tap the stock to turn cards onto the waste. Pick Draw 1 or Draw 3 '
        'before a new game — undo is unlimited either way.',
    illustration: _DrawPicture(),
  ),
  TutorialPage(
    title: 'Daily Deal',
    body:
        'Everyone gets the same seeded deal each day. Win to grow your '
        'streak. Hints use a free streak hint or a short video.',
    illustration: _DailyPicture(),
  ),
];

Future<void> openTutorial(BuildContext context) =>
    openHowToPlay(context, solitaireTutorialPages);

class _RunPicture extends StatelessWidget {
  const _RunPicture();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    Widget chip(String rank, Suit suit, Color color) => Container(
      width: 36,
      height: 48,
      alignment: Alignment.center,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: VintageCasino.ivory,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: VintageCasino.gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            rank,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontFamily: VintageCasino.displayFont,
              fontSize: 12,
              height: 1,
            ),
          ),
          SuitGlyph(suit: suit, size: 14, color: color),
        ],
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        chip('K', Suit.spades, VintageCasino.suitBlack),
        chip('Q', Suit.hearts, VintageCasino.suitRed),
        chip('J', Suit.clubs, VintageCasino.suitBlack),
        Icon(Icons.arrow_forward_rounded, color: colors.textMuted),
      ],
    );
  }
}

class _DrawPicture extends StatelessWidget {
  const _DrawPicture();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 60,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: const LinearGradient(
              colors: [VintageCasino.burgundy, VintageCasino.burgundyDeep],
            ),
            border: Border.all(color: VintageCasino.gold, width: 2),
          ),
        ),
        const SizedBox(width: 10),
        Icon(Icons.east_rounded, color: VintageCasino.gold.withValues(alpha: 0.8)),
        const SizedBox(width: 10),
        Container(
          width: 44,
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: VintageCasino.ivory,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: VintageCasino.ivoryEdge),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'A',
                style: TextStyle(
                  color: VintageCasino.suitRed,
                  fontWeight: FontWeight.w700,
                  fontFamily: VintageCasino.displayFont,
                  height: 1,
                ),
              ),
              SuitGlyph(
                suit: Suit.hearts,
                size: 16,
                color: VintageCasino.suitRed,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DailyPicture extends StatelessWidget {
  const _DailyPicture();

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.calendar_month_rounded,
      size: 72,
      color: VintageCasino.gold,
    );
  }
}
