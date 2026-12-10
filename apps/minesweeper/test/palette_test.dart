import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:minesweeper/widgets/naval_art.dart';

/// The colors of the sea, in every color theme a player can unlock.
void main() {
  const themes = {
    'midnight': CalmColors.calm,
    'forest': CalmColors.forest,
    'dusk': CalmColors.dusk,
    'ember': CalmColors.ember,
  };

  for (final MapEntry(key: name, value: colors) in themes.entries) {
    group('the sea in the $name theme', () {
      final p = NavalPalette.of(colors);
      double on(Color color, Color water) =>
          NavalPalette.contrast(color, water);

      test('is blue water, not near-black', () {
        for (final water in [
          p.abyss,
          p.deepWater,
          p.deepWaterLow,
          p.shallowWater,
          p.shallowLight,
        ]) {
          expect(water.b, greaterThan(water.r), reason: '$water');
          expect(water.b, greaterThan(0.2), reason: '$water');
        }
        // Even the gaps between tiles are lighter than the page.
        expect(
          p.abyss.computeLuminance(),
          greaterThan(colors.background.computeLuminance() * 1.5),
        );
        expect(p.deepWater.computeLuminance(), greaterThan(0.04));
        expect(p.deepWaterLow.computeLuminance(), greaterThan(0.03));
      });

      test('stays calm: swept water is clearly lighter than unswept, and '
          'neither is bright', () {
        expect(on(p.shallowWater, p.deepWater), greaterThan(1.8));
        expect(p.litWater.computeLuminance(), lessThan(0.2));
        expect(p.deepWater.computeLuminance(), lessThan(0.07));
      });

      test('every sonar number stands out from the brightest swept water', () {
        for (var n = 1; n <= 8; n++) {
          final number = p.number(n);
          expect(
            on(number, p.litWater),
            greaterThanOrEqualTo(NavalPalette.numberContrast),
            reason: 'number $n',
          );
          expect(on(number, p.shallowWater), greaterThan(4), reason: '$n');
        }
        // (3:1 is the least that large, bold text should have.)
        expect(NavalPalette.numberContrast, greaterThanOrEqualTo(3.5));
      });

      test('buoys and mines stand out from unswept water', () {
        expect(on(p.buoyWhite, p.deepWater), greaterThan(9));
        expect(on(p.buoyRed, p.deepWater), greaterThan(3));
        expect(on(p.pennant, p.deepWater), greaterThan(6));
        expect(on(p.mineHorn, p.deepWater), greaterThan(4.5));
        expect(on(p.mineLight, p.deepWater), greaterThan(4));
        // The wave marks are texture: visible, but far quieter than
        // anything that matters.
        expect(on(p.deepMark, p.deepWater), inInclusiveRange(1.8, 3));
      });

      test('the ship stands out from swept water', () {
        expect(on(p.hullLight, p.litWater), greaterThan(3));
        expect(on(p.houseTop, p.litWater), greaterThan(3));
        expect(on(p.hullEdge, p.litWater), greaterThan(2.3));
      });
    });
  }

  test('the sea still takes its tint from the theme', () {
    final seas = {
      for (final colors in themes.values) NavalPalette.of(colors).shallowWater,
    };
    expect(seas, hasLength(themes.length));
  });
}
