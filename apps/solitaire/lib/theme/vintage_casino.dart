import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'felt_backdrop.dart';

/// Deep green felt, cream cards, burgundy & gold — Solitaire's own look.
abstract final class VintageCasino {
  static const felt = Color(0xFF0F3D2E);
  static const feltDeep = Color(0xFF0A2A20);
  static const feltHighlight = Color(0xFF165A42);
  static const surface = Color(0xFF143D31);
  static const surfaceHigh = Color(0xFF1C4F3F);
  static const gridLine = Color(0xFF2A6B54);
  static const boxLine = Color(0xFFC9A227);
  static const text = Color(0xFFF4EFE4);
  static const textMuted = Color(0xFFB7C9BE);
  static const accent = Color(0xFFD4AF37);
  static const error = Color(0xFFC45C5C);

  static const ivory = Color(0xFFF7F1E3);
  static const ivoryEdge = Color(0xFFE4D8C0);
  static const burgundy = Color(0xFF6B1E2A);
  static const burgundyDeep = Color(0xFF4A121C);
  static const gold = Color(0xFFD4AF37);
  static const goldSoft = Color(0xFFE8C96A);
  static const suitRed = Color(0xFFB01A2E);
  static const suitBlack = Color(0xFF1A1A1A);

  static const colors = CalmColors(
    background: feltDeep,
    surface: surface,
    surfaceHigh: surfaceHigh,
    gridLine: gridLine,
    boxLine: boxLine,
    text: text,
    textMuted: textMuted,
    accent: accent,
    error: error,
  );

  static const displayFont = 'Cinzel';
  static const bodyFont = 'Libre Baskerville';

  static TextStyle display({
    double fontSize = 28,
    FontWeight weight = FontWeight.w600,
    Color color = gold,
    double letterSpacing = 1.6,
  }) {
    final wght = switch (weight) {
      FontWeight.w500 => 500.0,
      FontWeight.w700 => 700.0,
      FontWeight.w800 => 800.0,
      _ => 600.0,
    };
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', wght)],
      color: color,
      letterSpacing: letterSpacing,
      height: 1.15,
    );
  }

  static TextStyle body({
    double fontSize = 15,
    FontWeight weight = FontWeight.w400,
    Color color = text,
    FontStyle style = FontStyle.normal,
  }) {
    return TextStyle(
      fontFamily: bodyFont,
      fontSize: fontSize,
      fontWeight: weight,
      fontStyle: style,
      color: color,
      height: 1.35,
    );
  }
}

/// First in [solitaireThemes] so every player starts here.
const vintageCasinoTheme = CalmThemeOption(
  id: 'vintage_casino',
  name: 'Vintage Casino',
  colors: VintageCasino.colors,
  backdrop: FeltBackdrop.create,
);

/// Vintage Casino first, then the shared calm looks (unlocked via streaks).
const solitaireThemes = [
  vintageCasinoTheme,
  CalmThemes.midnight,
  CalmThemes.forest,
  CalmThemes.dusk,
  CalmThemes.ember,
];
