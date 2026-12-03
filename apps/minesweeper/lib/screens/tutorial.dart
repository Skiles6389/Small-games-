import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/naval_art.dart';

/// The four "How to play" cards. Shown on first launch and from Settings.
const List<TutorialPage> minefieldTutorialPages = [
  TutorialPage(
    title: 'Keep the ship safe',
    body:
        'Your ship sits in the middle of a minefield. Find every mine and '
        'mark it with a buoy, so the ship is safe from the blast.',
    illustration: _ShipPicture(),
  ),
  TutorialPage(
    title: 'Read the sonar',
    body:
        'A number tells you how many mines touch that tile. The water '
        'around the ship is already clear, so start from there.',
    illustration: _SonarPicture(),
  ),
  TutorialPage(
    title: 'Sweep and mark',
    body:
        'Tap deep water to sweep it. Hold a tile, or switch to Buoy, to '
        'mark a mine. Tap a number that has all its buoys to sweep the '
        'rest around it.',
    illustration: _MarkPicture(),
  ),
  TutorialPage(
    title: 'One blast sinks the ship',
    body:
        'Sweep a mine and the whole field goes up. A short video repairs '
        'the ship, once per board. Clear the daily minefield day after day '
        'and your streak earns free sonar scans and new colors.',
    illustration: _BlastPicture(),
  ),
];

/// Opens the tutorial on top of the current screen (used by Settings).
Future<void> openTutorial(BuildContext context) =>
    openHowToPlay(context, minefieldTutorialPages);

/// The pictures are drawings, so the text-size setting must not stretch
/// the numbers inside them out of their tiles.
class _Picture extends StatelessWidget {
  const _Picture({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withNoTextScaling(child: child);
}

/// One tile of sea: deep or cleared, with an optional number or piece.
class _Tile extends StatelessWidget {
  const _Tile({this.number, this.child, this.clear = false});

  final int? number;
  final Widget? child;
  final bool clear;

  static const double size = 46;

  @override
  Widget build(BuildContext context) {
    final palette = NavalPalette.of(CalmColors.of(context));
    return Container(
      width: size,
      height: size,
      margin: const EdgeInsets.all(1.5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: clear ? palette.shallowWater : palette.deepWater,
        borderRadius: BorderRadius.circular(8),
      ),
      child:
          child ??
          (number == null
              ? null
              : Text(
                  '$number',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: palette.number(number!),
                  ),
                )),
    );
  }
}

/// The ship in clear water, with mines waiting further out.
class _ShipPicture extends StatelessWidget {
  const _ShipPicture();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final (size, alpha) in [(200.0, 0.10), (140.0, 0.16)])
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: colors.accent.withValues(alpha: alpha * 2.2),
                ),
                color: colors.accent.withValues(alpha: alpha * 0.5),
              ),
            ),
          const ShipPicture(width: 36),
          const Positioned(left: 14, top: 40, child: MinePicture(size: 34)),
          const Positioned(right: 20, top: 24, child: MinePicture(size: 34)),
          const Positioned(right: 8, bottom: 44, child: MinePicture(size: 34)),
          const Positioned(left: 36, bottom: 14, child: BuoyPicture(size: 38)),
        ],
      ),
    );
  }
}

/// A "2" with two of its neighbours marked.
class _SonarPicture extends StatelessWidget {
  const _SonarPicture();

  @override
  Widget build(BuildContext context) {
    return const _Picture(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Tile(child: BuoyPicture(size: 40)),
              _Tile(),
              _Tile(child: BuoyPicture(size: 40)),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Tile(clear: true, number: 1),
              _Tile(clear: true, number: 2),
              _Tile(clear: true, number: 1),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Tile(clear: true),
              _Tile(clear: true),
              _Tile(clear: true),
            ],
          ),
        ],
      ),
    );
  }
}

/// A buoy on a tile, between the Sweep and Buoy buttons.
class _MarkPicture extends StatelessWidget {
  const _MarkPicture();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RoundIcon(Icons.waves_rounded),
        SizedBox(width: 18),
        _Picture(child: _Tile(child: BuoyPicture(size: 42))),
        SizedBox(width: 18),
        _RoundIcon(Icons.flag_rounded, active: true),
      ],
    );
  }
}

/// A mine that went off, the wrecked ship and the sonar scan.
class _BlastPicture extends StatelessWidget {
  const _BlastPicture();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MinePicture(size: 64, hot: true),
        SizedBox(width: 22),
        ShipPicture(width: 38, damage: 1),
        SizedBox(width: 26),
        _RoundIcon(Icons.radar_rounded, active: true),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon(this.icon, {this.active = false});

  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? colors.accent.withValues(alpha: 0.16) : colors.surface,
      ),
      child: Icon(icon, size: 30, color: active ? colors.accent : colors.text),
    );
  }
}
