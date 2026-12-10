import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// Bright candy-jelly colors for the pieces.
@immutable
class BlockPalette {
  const BlockPalette(this.fills);

  final List<Color> fills;

  Color of(int colorIndex) => fills[colorIndex % fills.length];

  static BlockPalette ofTheme(CalmColors colors) => const BlockPalette([
    Color(0xFF5BDBFF), // bubblegum sky
    Color(0xFF3DFFC8), // lime jelly
    Color(0xFFFFC24A), // mango
    Color(0xFFFF6BA8), // raspberry
    Color(0xFFC58CFF), // grape
    Color(0xFFFFE566), // lemon drop
    Color(0xFF7CFF8E), // green apple
    Color(0xFFFF8F5C), // tangerine
  ]);
}
