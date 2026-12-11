import 'package:material_ui/material_ui.dart';

import 'gem_tile.dart';

/// Small logo mark for the home screen and tutorial.
class GemMark extends StatelessWidget {
  const GemMark({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    final tile = size * 0.42;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: size * 0.08,
            top: size * 0.18,
            child: Transform.rotate(
              angle: -0.18,
              child: GemTile(value: 8, size: tile),
            ),
          ),
          Positioned(
            right: size * 0.06,
            top: size * 0.12,
            child: Transform.rotate(
              angle: 0.22,
              child: GemTile(value: 64, size: tile * 0.9),
            ),
          ),
          Positioned(
            bottom: size * 0.06,
            child: GemTile(value: 2048, size: tile * 1.05),
          ),
        ],
      ),
    );
  }
}
