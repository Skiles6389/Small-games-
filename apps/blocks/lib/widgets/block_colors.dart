import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// Bright block colors that sit on the calm dark board.
@immutable
class BlockPalette {
  const BlockPalette(this.fills);

  final List<Color> fills;

  Color of(int colorIndex) => fills[colorIndex % fills.length];

  static BlockPalette ofTheme(CalmColors colors) => BlockPalette([
    const Color(0xFF5EC8FF), // sky
    const Color(0xFF7FCFC4), // mint (accent family)
    const Color(0xFFFFB86B), // apricot
    const Color(0xFFFF7B9C), // rose
    const Color(0xFFB5A0FF), // lilac
    const Color(0xFFFFD166), // gold
    const Color(0xFF6EE7B7), // seafoam
    const Color(0xFFFF8C6B), // coral
  ]);
}
