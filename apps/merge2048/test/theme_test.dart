import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:merge2048/theme/gem_merge.dart';
import 'package:merge2048/widgets/gem_palette.dart';

void main() {
  test('Gem Merge is the default look', () {
    expect(merge2048Themes.first, gemMergeTheme);
    expect(gemMergeTheme.id, 'gem_merge');
    expect(GemMerge.colors.background, const Color(0xFF1A100C));
    expect(GemMerge.colors.accent, GemMerge.gold);
  });

  test('gem palette covers classic powers of two through 2048', () {
    for (final value in [2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048]) {
      final style = GemPalette.styleFor(value);
      expect(style.name, isNotEmpty);
      expect(style.base, isNot(style.highlight));
    }
    expect(GemPalette.styleFor(2048).name, 'Diamond');
  });

  test('Cormorant Garamond font is bundled', () {
    expect(
      File('assets/fonts/CormorantGaramond-Variable.ttf').existsSync(),
      isTrue,
    );
  });

  test('web theme-color is jewelry-box wood, not neon purple', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('#1A100C'));
    expect(html, isNot(contains('#0B0614')));
    expect(html, isNot(contains('#FF2E9A')));
    final manifest = File('web/manifest.json').readAsStringSync();
    expect(manifest, contains('#1A100C'));
  });
}
