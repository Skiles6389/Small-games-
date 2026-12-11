import 'package:material_ui/material_ui.dart';

/// Faceted gem look per tile value. Numbers stay readable on each stone.
class GemStyle {
  const GemStyle({
    required this.name,
    required this.base,
    required this.highlight,
    required this.shade,
    required this.numberColor,
  });

  final String name;
  final Color base;
  final Color highlight;
  final Color shade;
  final Color numberColor;
}

abstract final class GemPalette {
  static const _styles = <int, GemStyle>{
    2: GemStyle(
      name: 'Quartz',
      base: Color(0xFFE8DFD0),
      highlight: Color(0xFFFFF8EE),
      shade: Color(0xFFB8A990),
      numberColor: Color(0xFF4A3A28),
    ),
    4: GemStyle(
      name: 'Rose quartz',
      base: Color(0xFFE8B8C8),
      highlight: Color(0xFFFFD6E4),
      shade: Color(0xFFB07888),
      numberColor: Color(0xFF4A2030),
    ),
    8: GemStyle(
      name: 'Amethyst',
      base: Color(0xFF9B6BC7),
      highlight: Color(0xFFD4A8FF),
      shade: Color(0xFF5A3480),
      numberColor: Color(0xFFFFF5FF),
    ),
    16: GemStyle(
      name: 'Topaz',
      base: Color(0xFFE0A030),
      highlight: Color(0xFFFFD878),
      shade: Color(0xFF8A5808),
      numberColor: Color(0xFF2A1800),
    ),
    32: GemStyle(
      name: 'Peridot',
      base: Color(0xFF7CB830),
      highlight: Color(0xFFC8F070),
      shade: Color(0xFF3A6810),
      numberColor: Color(0xFF142008),
    ),
    64: GemStyle(
      name: 'Emerald',
      base: Color(0xFF1FA86A),
      highlight: Color(0xFF6AF0B0),
      shade: Color(0xFF0A5A38),
      numberColor: Color(0xFFF0FFF8),
    ),
    128: GemStyle(
      name: 'Aquamarine',
      base: Color(0xFF2A9CC8),
      highlight: Color(0xFF7AE0FF),
      shade: Color(0xFF0A5070),
      numberColor: Color(0xFFF0FBFF),
    ),
    256: GemStyle(
      name: 'Sapphire',
      base: Color(0xFF2A5AD0),
      highlight: Color(0xFF78A8FF),
      shade: Color(0xFF102878),
      numberColor: Color(0xFFF2F6FF),
    ),
    512: GemStyle(
      name: 'Ruby',
      base: Color(0xFFC02848),
      highlight: Color(0xFFFF7898),
      shade: Color(0xFF680818),
      numberColor: Color(0xFFFFF0F4),
    ),
    1024: GemStyle(
      name: 'Garnet',
      base: Color(0xFFA01030),
      highlight: Color(0xFFFF6080),
      shade: Color(0xFF500010),
      numberColor: Color(0xFFFFF0F4),
    ),
    2048: GemStyle(
      name: 'Diamond',
      base: Color(0xFFE8F4FF),
      highlight: Color(0xFFFFFFFF),
      shade: Color(0xFF88A8C8),
      numberColor: Color(0xFF203848),
    ),
  };

  static GemStyle styleFor(int value) {
    final known = _styles[value];
    if (known != null) return known;
    // Beyond 2048: deeper gold-diamond glow.
    return const GemStyle(
      name: 'Crown jewel',
      base: Color(0xFFF0D060),
      highlight: Color(0xFFFFF0B0),
      shade: Color(0xFFA87810),
      numberColor: Color(0xFF302000),
    );
  }
}
