import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The CnG Productions logo, white on nothing. The file is in this
/// package (`assets/branding/`), so every game can show it.
///
/// It is the Come n Go mark and wordmark with "PRODUCTIONS" under them;
/// `tool/make_studio_logo.py` says how it was made.
abstract final class StudioLogo {
  /// The studio's name, for screen readers.
  static const name = 'CnG Productions';

  /// The picture's place among the app's assets.
  static const asset =
      'packages/game_core/assets/branding/cng_productions_logo_white.png';

  /// The picture's shape: its width divided by its height.
  static const aspectRatio = 1440 / 1220;

  /// Reads and decodes the logo. A game does this before `runApp`, so
  /// that the very first frame can draw it: the phone's own launch screen
  /// shows the same logo in the same place, and a frame without it would
  /// make the logo blink.
  static Future<ui.Image> load({AssetBundle? bundle}) async {
    final data = await (bundle ?? rootBundle).load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }
}

/// The opening screen: the studio's logo in the middle of a black screen,
/// shown for a moment over the app and then faded away.
///
/// The app is already there underneath, so nothing has to load when the
/// logo goes. A tap anywhere skips it. For players who asked for less
/// motion there is no fade: the logo is simply gone when its time is up.
///
/// The phone's own launch screen (LaunchScreen.storyboard on iOS,
/// launch_background.xml on Android) shows the same logo at the same
/// size ([logoWidth]) on the same black, so the one runs into the other
/// without a jump.
class StudioIntro extends StatefulWidget {
  const StudioIntro({
    super.key,
    required this.child,
    this.logo,
    this.hold = const Duration(milliseconds: 1200),
    this.fade = const Duration(milliseconds: 300),
    this.logoWidth = 240,
  });

  /// The app.
  final Widget child;

  /// The logo, decoded ahead of time (see [StudioLogo.load]). Without
  /// one it is read from the assets, which takes a frame or two.
  final ui.Image? logo;

  /// How long the logo stays before it starts to fade.
  final Duration hold;

  /// How long the fade takes.
  final Duration fade;

  /// How wide the logo is drawn, the same as on the phone's own launch
  /// screen. (On a narrower screen it shrinks to fit.)
  final double logoWidth;

  @override
  State<StudioIntro> createState() => _StudioIntroState();
}

class _StudioIntroState extends State<StudioIntro>
    with SingleTickerProviderStateMixin {
  /// Runs from 0 to 1 over the hold and the fade together.
  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: widget.hold + widget.fade,
  );
  bool _done = false;
  bool _still = false;

  /// The part of [_run] that is the hold.
  double get _holdShare {
    final whole = (widget.hold + widget.fade).inMicroseconds;
    return whole == 0 ? 1 : widget.hold.inMicroseconds / whole;
  }

  @override
  void initState() {
    super.initState();
    _run
      ..addListener(_onTick)
      ..forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
  }

  void _onTick() {
    // Without a fade the logo goes the moment the hold is over.
    final over = _run.isCompleted || (_still && _run.value >= _holdShare);
    if (over && !_done) _finish();
  }

  void _finish() {
    _run.stop();
    setState(() => _done = true);
  }

  /// A tap: straight to the app (through the quick fade, unless motion
  /// is reduced).
  void _skip() {
    if (_done) return;
    if (_still) {
      _finish();
    } else if (_run.value < _holdShare) {
      _run.forward(from: _holdShare);
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final logo = widget.logo;
    return Stack(
      fit: StackFit.expand,
      children: [
        // The app is built underneath, but can not be touched or read
        // out until the logo has gone.
        ExcludeSemantics(child: IgnorePointer(child: widget.child)),
        GestureDetector(
          key: const ValueKey('studio-intro'),
          behavior: HitTestBehavior.opaque,
          onTap: _skip,
          child: FadeTransition(
            opacity: _run.drive(
              Tween(begin: 1.0, end: 0.0).chain(
                CurveTween(
                  curve: Interval(_holdShare, 1, curve: Curves.easeOut),
                ),
              ),
            ),
            child: ColoredBox(
              color: Colors.black,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Semantics(
                    label: StudioLogo.name,
                    image: true,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: widget.logoWidth),
                      child: AspectRatio(
                        aspectRatio: StudioLogo.aspectRatio,
                        child: logo != null
                            ? RawImage(
                                image: logo,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.medium,
                              )
                            : const Image(
                                image: AssetImage(StudioLogo.asset),
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.medium,
                                excludeFromSemantics: true,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
