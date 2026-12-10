import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/block_mark.dart';

/// The "How to play" cards. Shown on first launch and from Settings.
const List<TutorialPage> blocksTutorialPages = [
  TutorialPage(
    title: 'Fit the pieces',
    body:
        'Drag a colorful piece from the tray onto the 8×8 board. Pieces '
        'keep their shape — they never rotate.',
    illustration: BlockMark(size: 120),
  ),
  TutorialPage(
    title: 'Clear rows and columns',
    body:
        'Fill a whole row or column and it clears. Several can clear at '
        'once for a bigger bonus.',
    illustration: _ClearPicture(),
  ),
  TutorialPage(
    title: 'Chain combos',
    body:
        'Clear lines on back-to-back moves to build a combo multiplier. '
        'When the tray is empty, three new pieces appear.',
    illustration: _ComboPicture(),
  ),
  TutorialPage(
    title: 'One more try',
    body:
        'If nothing fits, the round is over. A short video can clear some '
        'blocks so you can continue — once per game. Play the daily board '
        'to grow your streak.',
    illustration: _ContinuePicture(),
  ),
];

Future<void> openTutorial(BuildContext context) =>
    openHowToPlay(context, blocksTutorialPages);

class _ClearPicture extends StatelessWidget {
  const _ClearPicture();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    Widget cell(Color color) => Container(
      width: 28,
      height: 28,
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            cell(const Color(0xFF5EC8FF)),
            cell(const Color(0xFFFFB86B)),
            cell(const Color(0xFFFF7B9C)),
            cell(colors.accent),
          ],
        ),
        const SizedBox(height: 8),
        Icon(Icons.arrow_downward_rounded, color: colors.textMuted),
        const SizedBox(height: 8),
        Text(
          'Row clears',
          style: TextStyle(color: colors.textMuted, fontSize: 13),
        ),
      ],
    );
  }
}

class _ComboPicture extends StatelessWidget {
  const _ComboPicture();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '×3',
          style: TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w300,
            color: colors.accent,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Combo',
          style: TextStyle(color: colors.textMuted, fontSize: 14),
        ),
      ],
    );
  }
}

class _ContinuePicture extends StatelessWidget {
  const _ContinuePicture();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Icon(
      Icons.play_circle_outline_rounded,
      size: 72,
      color: colors.accent,
    );
  }
}
