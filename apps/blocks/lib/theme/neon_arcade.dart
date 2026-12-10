import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'neon_backdrop.dart';

/// Near-black deep purple + magenta neon — Block Drop's own look, so it no
/// longer shares Midnight navy with Sudoku / Minefield.
abstract final class NeonArcade {
  static const background = Color(0xFF0B0614);
  static const surface = Color(0xFF140A22);
  static const surfaceHigh = Color(0xFF1E1233);
  static const gridLine = Color(0xFF5A1A6E);
  static const boxLine = Color(0xFFFF2E9A);
  static const text = Color(0xFFF5EEFF);
  static const textMuted = Color(0xFFA892C4);
  static const accent = Color(0xFFFF2E9A);
  static const error = Color(0xFFFF6B8A);

  static const hotPink = Color(0xFFFF2E9A);
  static const electricBlue = Color(0xFF2E8BFF);
  static const lime = Color(0xFF7CFF2E);
  static const orange = Color(0xFFFF8A1F);
  static const cyan = Color(0xFF2EFFF0);
  static const violet = Color(0xFFB44DFF);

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

  /// Arcade display face (OFL Orbitron, bundled under assets/fonts).
  static const fontFamily = 'Orbitron';

  static TextStyle display({
    double fontSize = 22,
    FontWeight weight = FontWeight.w700,
    Color color = hotPink,
    double letterSpacing = 1.4,
    List<Shadow>? shadows,
  }) {
    final wght = switch (weight) {
      FontWeight.w500 => 500.0,
      FontWeight.w600 => 600.0,
      _ => 700.0,
    };
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', wght)],
      color: color,
      letterSpacing: letterSpacing,
      shadows: shadows ??
          [
            Shadow(color: color.withValues(alpha: 0.85), blurRadius: 12),
            Shadow(color: color.withValues(alpha: 0.4), blurRadius: 24),
          ],
    );
  }
}

/// First in [blocksThemes] so every player starts here.
const neonArcadeTheme = CalmThemeOption(
  id: 'neon_arcade',
  name: 'Neon Arcade',
  colors: NeonArcade.colors,
  backdrop: NeonArcadeBackdrop.create,
);

/// Neon Arcade first, then the shared calm looks (unlocked via streaks).
const blocksThemes = [
  neonArcadeTheme,
  CalmThemes.midnight,
  CalmThemes.forest,
  CalmThemes.dusk,
  CalmThemes.ember,
];
