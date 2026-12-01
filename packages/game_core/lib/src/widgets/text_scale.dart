import 'package:material_ui/material_ui.dart';

import '../settings/settings_controller.dart';

/// Applies the "Larger text" setting to everything below it.
///
/// It builds on the text size chosen in the phone's own settings, and caps
/// the total so fixed game layouts (boards, number pads) still fit.
///
/// Put it in `MaterialApp.builder`. Widgets whose text must fit a fixed box
/// can read [isLarger] and size themselves instead of being scaled.
class CalmTextScale extends StatelessWidget {
  const CalmTextScale({
    super.key,
    required this.settings,
    required this.child,
    this.largerFactor = 1.2,
    this.maxScale = 1.5,
  });

  final SettingsController settings;
  final Widget child;

  /// How much bigger text gets when the setting is on.
  final double largerFactor;

  /// Upper limit for the phone's scale and [largerFactor] combined.
  final double maxScale;

  /// True when the player turned "Larger text" on.
  static bool isLarger(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LargerTextMarker>()?.larger ??
      false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final larger = settings.largerText;
        final media = MediaQuery.of(context);
        final scaler = _BoostedTextScaler(
          media.textScaler,
          larger ? largerFactor : 1,
        ).clamp(maxScaleFactor: maxScale);
        return MediaQuery(
          data: media.copyWith(textScaler: scaler),
          child: _LargerTextMarker(larger: larger, child: child),
        );
      },
    );
  }
}

class _LargerTextMarker extends InheritedWidget {
  const _LargerTextMarker({required this.larger, required super.child});

  final bool larger;

  @override
  bool updateShouldNotify(_LargerTextMarker old) => old.larger != larger;
}

/// The phone's own text scaling, made a bit bigger.
class _BoostedTextScaler extends TextScaler {
  const _BoostedTextScaler(this.base, this.factor);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _BoostedTextScaler &&
      other.base == base &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}
