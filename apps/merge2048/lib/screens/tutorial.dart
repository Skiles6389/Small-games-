import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/gem_mark.dart';
import '../widgets/gem_tile.dart';

const List<TutorialPage> merge2048TutorialPages = [
  TutorialPage(
    title: 'Swipe to slide',
    body:
        'Swipe the board (or use arrow keys / WASD on the web) to slide every '
        'gem at once. Matching gems that meet merge into a rarer stone.',
    illustration: GemMark(size: 120),
  ),
  TutorialPage(
    title: 'Grow rarer jewels',
    body:
        'Quartz becomes amethyst, then emerald, sapphire, ruby — and a '
        'diamond at 2048. Each merge adds its value to your score.',
    illustration: _MergePicture(),
  ),
  TutorialPage(
    title: 'Undo and keep going',
    body:
        'One free undo per game; more with a short video. Reach 2048 and you '
        'can keep playing for a higher score. Progress is saved when you leave.',
    illustration: _UndoPicture(),
  ),
];

Future<void> openTutorial(BuildContext context) =>
    openHowToPlay(context, merge2048TutorialPages);

class _MergePicture extends StatelessWidget {
  const _MergePicture();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GemTile(value: 512, size: 44),
        SizedBox(width: 8),
        Icon(Icons.add, color: Color(0xFFC4B49A)),
        SizedBox(width: 8),
        GemTile(value: 512, size: 44),
        SizedBox(width: 8),
        Icon(Icons.arrow_forward_rounded, color: Color(0xFFC4B49A)),
        SizedBox(width: 8),
        GemTile(value: 1024, size: 52),
      ],
    );
  }
}

class _UndoPicture extends StatelessWidget {
  const _UndoPicture();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Icon(Icons.undo_rounded, size: 72, color: colors.accent);
  }
}
