import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// How a sea that can be zoomed and moved around is being looked at right
/// now. The view (`MinefieldView`) keeps it up to date; the board reads it
/// to draw only what can be seen, as sharply as the zoom calls for, and
/// to tell a tap from the fingers of a pinch.
class SeaWindow {
  SeaWindow(this.transform);

  /// The pan and zoom of the scene the board is part of.
  final TransformationController transform;

  /// The size of the opening the scene is seen through.
  Size viewport = Size.zero;

  /// Where the board's top left corner is in the scene.
  Offset origin = Offset.zero;

  /// True for a sea far bigger than its view, which is dragged about all
  /// the time. False for one that fits whole and is only moved while it
  /// is pinched larger.
  bool roams = false;

  /// True while the zoom is changing: fingers are pinching, or the view
  /// is gliding somewhere. (Pictures are made sharp again once it rests.)
  final ValueNotifier<bool> zooming = ValueNotifier(false);

  /// Fingers on the view right now, and whether there has been more than
  /// one since the first of them came down. Two fingers are a pinch, and
  /// a pinch must never sweep a cell or drop a buoy.
  int _fingers = 0;
  bool _severalFingers = false;

  /// What the last touch was made with (a finger, a mouse).
  PointerDeviceKind lastKind = PointerDeviceKind.touch;

  bool get severalFingers => _severalFingers;

  /// Called when a second finger comes down. (The board uses it to stop
  /// waiting for the first one to turn into a long press: a finger that
  /// rests while its partner arrives is half of a pinch.)
  VoidCallback? onSecondFinger;

  void fingerDown(PointerDeviceKind kind) {
    if (_fingers == 0) _severalFingers = false;
    _fingers++;
    if (_fingers > 1) {
      _severalFingers = true;
      onSecondFinger?.call();
    }
    lastKind = kind;
  }

  void fingerUp() {
    if (_fingers > 0) _fingers--;
  }

  /// How much the scene is enlarged (1 = life size).
  double get zoom => transform.value.storage[0];

  /// The part of the scene in view.
  Rect get sceneInView {
    final matrix = transform.value.storage;
    final scale = zoom;
    return Rect.fromLTWH(
      -matrix[12] / scale,
      -matrix[13] / scale,
      viewport.width / scale,
      viewport.height / scale,
    );
  }

  /// The part of the board in view, measured from its top left corner.
  /// (It may reach past the board's edges.)
  Rect get boardInView => sceneInView.shift(-origin);

  void dispose() => zooming.dispose();
}
