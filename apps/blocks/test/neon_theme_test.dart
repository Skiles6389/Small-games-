import 'dart:io';

import 'package:blocks/theme/neon_arcade.dart';
import 'package:blocks/widgets/block_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Neon Arcade is the default Block Drop look', () {
    expect(blocksThemes.first, neonArcadeTheme);
    expect(neonArcadeTheme.id, 'neon_arcade');
    expect(NeonArcade.colors.background, const Color(0xFF0B0614));
    expect(NeonArcade.colors.accent, NeonArcade.hotPink);
    expect(NeonArcade.colors.background, isNot(CalmColors.calm.background));
  });

  test('piece palette uses neon candy colors', () {
    final palette = BlockPalette.ofTheme(NeonArcade.colors);
    expect(palette.of(0), NeonArcade.hotPink);
    expect(palette.of(1), NeonArcade.electricBlue);
    expect(palette.of(2), NeonArcade.lime);
    expect(palette.of(3), NeonArcade.orange);
    expect(palette.of(4), NeonArcade.cyan);
    expect(palette.of(5), NeonArcade.violet);
  });

  test('Orbitron OFL font is bundled', () {
    expect(File('assets/fonts/Orbitron-Variable.ttf').existsSync(), isTrue);
    expect(File('assets/fonts/OFL.txt').existsSync(), isTrue);
    expect(File('assets/fonts/OFL.txt').readAsStringSync(), contains('SIL'));
  });

  test('web theme-color is neon purple, not midnight navy', () {
    final html = File('web/index.html').readAsStringSync();
    final manifest = File('web/manifest.json').readAsStringSync();
    expect(html, contains('#0B0614'));
    expect(html, isNot(contains('#0D1626')));
    expect(manifest, contains('#0B0614'));
    expect(html, contains('#FF2E9A'));
  });
}
