import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/neon_arcade.dart';

/// Saturated neon jelly colors for the pieces.
@immutable
class BlockPalette {
  const BlockPalette(this.fills);

  final List<Color> fills;

  Color of(int colorIndex) => fills[colorIndex % fills.length];

  static BlockPalette ofTheme(CalmColors colors) => const BlockPalette([
    NeonArcade.hotPink,
    NeonArcade.electricBlue,
    NeonArcade.lime,
    NeonArcade.orange,
    NeonArcade.cyan,
    NeonArcade.violet,
  ]);
}
