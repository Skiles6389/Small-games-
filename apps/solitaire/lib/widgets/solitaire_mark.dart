import 'package:material_ui/material_ui.dart';

import '../theme/vintage_casino.dart';

/// Home-screen logo: cream ace of spades on burgundy with a gold rim.
class SolitaireMark extends StatelessWidget {
  const SolitaireMark({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            colors: [VintageCasino.feltHighlight, VintageCasino.feltDeep],
          ),
          border: Border.all(color: VintageCasino.gold, width: size * 0.04),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: size * 0.12,
              offset: Offset(0, size * 0.04),
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: size * 0.62,
            height: size * 0.86,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.06),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [VintageCasino.ivory, Color(0xFFE8DCC8)],
              ),
              border: Border.all(color: VintageCasino.gold, width: 1.5),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'A',
                  style: TextStyle(
                    fontFamily: VintageCasino.displayFont,
                    fontSize: size * 0.22,
                    fontWeight: FontWeight.w700,
                    color: VintageCasino.suitBlack,
                    height: 1,
                  ),
                ),
                Text(
                  '♠',
                  style: TextStyle(
                    fontSize: size * 0.28,
                    color: VintageCasino.suitBlack,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
