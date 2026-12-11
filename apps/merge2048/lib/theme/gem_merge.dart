import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'velvet_backdrop.dart';

/// Warm dark wood / velvet jewelry box with gold trim — Gem Merge's look.
abstract final class GemMerge {
  static const background = Color(0xFF1A100C);
  static const surface = Color(0xFF2A1C14);
  static const surfaceHigh = Color(0xFF3A281C);
  static const gridLine = Color(0xFF5C4030);
  static const boxLine = Color(0xFFC9A227);
  static const text = Color(0xFFF7EEDC);
  static const textMuted = Color(0xFFC4B49A);
  static const accent = Color(0xFFD4AF37);
  static const error = Color(0xFFE07070);

  static const gold = Color(0xFFD4AF37);
  static const goldSoft = Color(0xFFE8D5A3);
  static const velvet = Color(0xFF3B1520);
  static const wood = Color(0xFF2A1C14);
  static const woodDeep = Color(0xFF1A100C);

  static const colors = CalmColors(
    background: background,
    surface: surface,
    surfaceHigh: surfaceHigh,
    gridLine: gridLine,
    boxLine: boxLine,
    text: text,
    textMuted: textMuted,
    accent: accent,
    error: error,
  );

  static const fontFamily = 'CormorantGaramond';

  static TextStyle display({
    double fontSize = 28,
    FontWeight weight = FontWeight.w600,
    Color color = gold,
    double letterSpacing = 1.2,
    List<Shadow>? shadows,
  }) {
    final wght = switch (weight) {
      FontWeight.w400 => 400.0,
      FontWeight.w500 => 500.0,
      FontWeight.w600 => 600.0,
      FontWeight.w700 => 700.0,
      _ => 600.0,
    };
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', wght)],
      color: color,
      letterSpacing: letterSpacing,
      shadows: shadows,
    );
  }
}

const gemMergeTheme = CalmThemeOption(
  id: 'gem_merge',
  name: 'Gem Merge',
  colors: GemMerge.colors,
  backdrop: VelvetBackdrop.create,
);

/// Jewelry-box first, then the shared calm looks (unlocked via streaks).
const merge2048Themes = [
  gemMergeTheme,
  CalmThemes.midnight,
  CalmThemes.forest,
  CalmThemes.dusk,
  CalmThemes.ember,
];
