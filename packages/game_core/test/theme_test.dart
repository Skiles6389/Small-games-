import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio between two opaque colors (1 = none, 21 = max).
double contrast(Color a, Color b) {
  double channel(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double luminance(Color c) =>
      0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
  final la = luminance(a);
  final lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('there are four themes with stable ids', () {
    expect(
      [for (final t in CalmThemes.all) t.id],
      ['midnight', 'forest', 'dusk', 'ember'],
    );
    expect(CalmThemes.standard, CalmThemes.midnight);
    expect(CalmThemes.midnight.colors, CalmColors.calm);
    expect({for (final t in CalmThemes.all) t.name}.length, 4);
  });

  test('an unknown theme id falls back to the standard look', () {
    expect(CalmThemes.byId('dusk'), CalmThemes.dusk);
    expect(CalmThemes.byId('lagoon'), CalmThemes.lagoon);
    expect(CalmThemes.byId('neon'), CalmThemes.standard);
    expect(CalmThemes.byId(null), CalmThemes.standard);
  });

  test('every theme is dark, calm and easy to read', () {
    // (The rainy theme is in this list too: see rain_test.dart for more.)
    for (final theme in CalmThemes.rainy) {
      final c = theme.colors;
      final name = theme.name;
      expect(
        ThemeData.estimateBrightnessForColor(c.background),
        Brightness.dark,
        reason: name,
      );
      // Main text and digits on the page and on the board.
      expect(contrast(c.text, c.background), greaterThan(11), reason: name);
      expect(contrast(c.text, c.surface), greaterThan(10), reason: name);
      // Player digits (accent) and secondary text.
      expect(contrast(c.accent, c.surface), greaterThan(7), reason: name);
      expect(contrast(c.textMuted, c.surface), greaterThan(4.5), reason: name);
      // Wrong digits, and the label on a filled button.
      expect(contrast(c.error, c.surface), greaterThan(5), reason: name);
      expect(contrast(c.background, c.accent), greaterThan(7), reason: name);
      // Grid lines must show, box lines more than cell lines.
      expect(contrast(c.boxLine, c.surface), greaterThan(2.2), reason: name);
      expect(
        contrast(c.boxLine, c.surface),
        greaterThan(contrast(c.gridLine, c.surface)),
        reason: name,
      );
      // Mistakes must not look like the player's own digits.
      expect(
        contrast(c.error, c.accent),
        isNot(closeTo(1, 0.02)),
        reason: name,
      );
      expect(
        (c.error.b - c.accent.b).abs() + (c.error.g - c.accent.g).abs(),
        greaterThan(0.2),
        reason: name,
      );
    }
  });

  test('themes really look different from each other', () {
    for (final a in CalmThemes.rainy) {
      for (final b in CalmThemes.rainy) {
        if (a == b) continue;
        expect(a.colors, isNot(b.colors));
        expect(a.colors.accent, isNot(b.colors.accent));
        expect(a.colors.background, isNot(b.colors.background));
      }
    }
  });

  test('CalmColors compares by value and blends between themes', () {
    expect(CalmColors.forest.copyWith(), CalmColors.forest);
    expect(CalmColors.forest.copyWith().hashCode, CalmColors.forest.hashCode);
    expect(
      CalmColors.forest.copyWith(accent: const Color(0xFF000000)),
      isNot(CalmColors.forest),
    );
    expect(CalmColors.calm.lerp(CalmColors.dusk, 0), CalmColors.calm);
    expect(CalmColors.calm.lerp(CalmColors.dusk, 1), CalmColors.dusk);
    final half = CalmColors.calm.lerp(CalmColors.dusk, 0.5);
    expect(half, isNot(CalmColors.calm));
    expect(half, isNot(CalmColors.dusk));
  });

  testWidgets('building a theme hands its colors to widgets', (tester) async {
    for (final theme in CalmThemes.all) {
      final data = CalmTheme.build(theme.colors);
      expect(data.brightness, Brightness.dark);
      expect(data.scaffoldBackgroundColor, theme.colors.background);
      expect(data.colorScheme.primary, theme.colors.accent);

      late CalmColors seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: data,
          home: Builder(
            builder: (context) {
              seen = CalmColors.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(seen, theme.colors);
    }
  });
}
