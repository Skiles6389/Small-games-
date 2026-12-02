import 'package:material_ui/material_ui.dart';

/// Where a banner ad is in its life.
enum BannerState {
  /// Being fetched. The strip is empty but already its full height.
  loading,

  /// On screen.
  loaded,

  /// Could not be fetched. The strip folds away.
  failed,
}

/// The reserved strip a banner ad lives in.
///
/// The point of it is that the game never jumps:
///
/// * While the ad is [BannerState.loading] the strip already takes up
///   [height], so nothing moves when the ad appears.
/// * If the ad [BannerState.failed] to load, the strip folds away smoothly
///   instead of leaving a blank gap.
///
/// Put it in a `Column` next to the game, never in a `Stack` over it, so an
/// ad can not cover the board or the controls.
class BannerStrip extends StatelessWidget {
  const BannerStrip({
    super.key,
    required this.height,
    required this.state,
    required this.child,
    this.padding = const EdgeInsets.symmetric(vertical: 6),
  });

  /// The height of the ad itself.
  final double height;
  final BannerState state;

  /// The ad. Only shown once [state] is [BannerState.loaded].
  final Widget child;

  /// Breathing room around the ad, so it does not touch the game's buttons.
  final EdgeInsets padding;

  /// The height a small anchored banner usually has on a screen this wide:
  /// 50 on narrow phones, 60 on most, 90 on tablets. Used by the placeholder
  /// and as the first guess before the ad network gives the real number.
  static double typicalHeight(double width) {
    if (width >= 728) return 90;
    return width >= 360 ? 60 : 50;
  }

  @override
  Widget build(BuildContext context) {
    final failed = state == BannerState.failed;
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: failed
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: padding,
              child: SizedBox(
                key: const ValueKey('banner-strip'),
                width: double.infinity,
                height: height,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 250),
                  opacity: state == BannerState.loaded ? 1 : 0,
                  child: Center(child: child),
                ),
              ),
            ),
    );
  }
}
