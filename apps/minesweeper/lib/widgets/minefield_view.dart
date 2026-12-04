import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/mine_board.dart';
import '../game/game_controller.dart';
import '../scenery/archipelago.dart';
import '../scenery/scenery_backdrop.dart';
import 'minefield_board.dart';
import 'naval_art.dart';
import 'sea_window.dart';

/// What the small view button on the game screen does when pressed.
enum SeaViewAction {
  /// Zooms out until the whole sea is in view.
  showWhole,

  /// Goes back to the ship, at a size that is comfortable to tap.
  backToShip,
}

/// The link between a [MinefieldView] and the view button, which lives
/// outside it (under the sea, where it can never cover a cell).
class SeaViewControls extends ChangeNotifier {
  SeaViewAction? _action;
  VoidCallback? _press;

  /// What the button would do right now. Null if there is nothing for it
  /// to do (the sea sits there whole), and so no button.
  SeaViewAction? get action => _action;

  void press() => _press?.call();

  void _set(SeaViewAction? action, VoidCallback? press) {
    _press = press;
    if (action == _action) return;
    _action = action;
    notifyListeners();
  }
}

/// Fits the board into the space it is given. There are three ways:
///
/// * **Whole.** Normally the whole board is shown, as large as it will
///   go, and stays put.
/// * **Whole, with zoom.** If that leaves its cells on the small side
///   (under [zoomableBelow]: the Hard sea on a phone), it is shown the
///   same way but can be pinched larger and then dragged about.
/// * **A sea to move around in.** If the whole board would only fit with
///   cells too small to tap (under [minFitCell]: Expert and Admiral, or
///   any big board on a small phone), it is shown at a comfortable size
///   ([panCell]) with the ship in the middle, and is dragged around and
///   pinched in or out, as far out as the whole sea with the islands
///   round it.
///
/// A drag is never taken for a tap, nor a tap for a drag: a finger that
/// moves more than a few pixels drags, one that does not taps. The two
/// fingers of a pinch never sweep or mark anything. And where the sea is
/// zoomed out until its cells are too small to hit, a tap zooms in there
/// instead of sweeping.
///
/// [overlays] (the pause and game-over panels) are laid over the board.
class MinefieldView extends StatefulWidget {
  const MinefieldView({
    super.key,
    required this.controller,
    this.overlays = const [],
    this.onBlastDone,
    this.onAllClearDone,
    this.controls,
  });

  final GameController controller;
  final List<Widget> overlays;
  final VoidCallback? onBlastDone;
  final VoidCallback? onAllClearDone;

  /// Told what the view button can do, and pressed through it.
  final SeaViewControls? controls;

  /// The smallest cell that is still comfortable to tap. If the whole
  /// board only fits with smaller cells, it becomes a sea to move around
  /// in.
  static const minFitCell = 26.0;

  /// A board that fits whole, but only with cells smaller than this, can
  /// be pinched larger.
  static const zoomableBelow = 30.0;

  /// The cell size of a sea that is moved around, at life size.
  static const panCell = 34.0;

  /// How far such a sea can be enlarged beyond that.
  static const maxZoom = 1.6;

  /// The width of the strip of sea and islands round a sea that is moved
  /// around: at least this, and more round the biggest (see [shoreFor]).
  static const panShore = 84.0;
  static const widestShore = 120.0;

  /// Cells never grow beyond this, even on a tablet.
  static const maxCell = 52.0;

  /// A cell this big is big enough (the Medium sea's are a little
  /// smaller on an ordinary phone). A sea whose cells would be bigger
  /// gives up to [islandRoom] on every side to the islands around it, but
  /// never so much that its cells get smaller than this.
  static const comfortableCell = 34.0;
  static const islandRoom = 28.0;

  /// The smallest sea is lower than the game-over panel's text and
  /// buttons need on a narrow phone. So the [overlays] may reach past the
  /// edges of a small sea, up to this size, where the screen has the
  /// room.
  static const minCoverHeight = 430.0;
  static const minCoverWidth = 366.0;

  /// How long the view takes to glide somewhere (to the whole sea, back
  /// to the ship).
  static const glideDuration = Duration(milliseconds: 520);

  /// The cell size at which the whole of [board] fits in [space], or null
  /// if that would be too small to tap (see [minFitCell]).
  static double? fitCell(MineBoard board, Size space) {
    double fill(Size room) =>
        math.min(room.width / board.columns, room.height / board.rows);
    final fit = fill(space);
    if (fit < minFitCell) return null;
    // Where the cells would be bigger than they need to be, the sea
    // stands back from the edges instead, and leaves room for islands.
    final roomy = fill(
      Size(space.width - 2 * islandRoom, space.height - 2 * islandRoom),
    );
    return math.min(math.min(fit, math.max(roomy, comfortableCell)), maxCell);
  }

  /// The width of the strip of sea and islands round [board] when it is
  /// a sea to move around in. A bigger sea gets a wider strip, so that
  /// its islands still show when it is zoomed all the way out.
  static double shoreFor(MineBoard board) =>
      (math.max(board.columns, board.rows) * panCell * 0.085).clamp(
        panShore,
        widestShore,
      );

  @override
  State<MinefieldView> createState() => MinefieldViewState();
}

enum _Mode { whole, zoomable, roaming }

class MinefieldViewState extends State<MinefieldView>
    with SingleTickerProviderStateMixin {
  GameController get _c => widget.controller;

  // ---- How the sea is laid out right now -----------------------------------

  _Mode _mode = _Mode.whole;

  /// The opening the sea is seen through, and the size of what is seen
  /// through it at life size (the board, and for a sea that is moved
  /// around the strip of islands round it).
  Size _space = Size.zero;
  Size _scene = Size.zero;

  /// How far the view can be zoomed out and in.
  double _least = 1;
  double _most = 1;

  /// How far past the edges of the scene the view may go. (Only so far
  /// that, zoomed all the way out, the scene sits in the middle of the
  /// opening.)
  Offset _slack = Offset.zero;

  /// The pan and zoom, shared with the board. Made anew whenever the
  /// layout changes.
  SeaWindow? _window;
  Object? _laidOutFor;

  // ---- Moving about ---------------------------------------------------------

  late final AnimationController _glide = AnimationController(
    vsync: this,
    duration: MinefieldView.glideDuration,
  )..addListener(_onGlide);
  (double, Offset) _glideFrom = (1, Offset.zero);
  (double, Offset) _glideTo = (1, Offset.zero);

  /// Where the player was looking when a mine went off. The view goes
  /// back there if the ship is repaired.
  (double, Offset)? _beforeBlast;

  int _seenSerial = 0;
  bool _still = false;
  bool _moved = false;

  /// True while the cells are too small on screen to hit (with a finger,
  /// or with a mouse if one is being used: [_mouse]).
  bool _tooSmall = false;
  bool _mouse = false;

  /// The pan and zoom right now (null for a sea that just sits there).
  @visibleForTesting
  SeaWindow? get window => _mode == _Mode.whole ? null : _window;

  @override
  void initState() {
    super.initState();
    _seenSerial = _c.lastEvent?.serial ?? 0;
    _c.addListener(_onGame);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(MinefieldView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onGame);
      _c.addListener(_onGame);
      _seenSerial = _c.lastEvent?.serial ?? 0;
      _beforeBlast = null;
    }
    if (old.controls != widget.controls) {
      old.controls?._set(null, null);
      _syncControlsSoon();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onGame);
    widget.controls?._set(null, null);
    _glide.dispose();
    _drop(_window);
    super.dispose();
  }

  void _drop(SeaWindow? window) {
    if (window == null) return;
    window.transform
      ..removeListener(_onTransform)
      ..dispose();
    window.dispose();
  }

  // ---- Geometry ---------------------------------------------------------------

  MineBoard get _board => _c.game.board;

  /// The view that shows the point [focus] of the scene in the middle of
  /// the opening, enlarged [zoom] times, or as near to that as the edges
  /// allow.
  Matrix4 _matrixFor(double zoom, Offset focus) {
    double along(double view, double content, double slack, double at) {
      // Smaller than the opening: in the middle of it.
      if (zoom * content <= view) return (view - zoom * content) / 2;
      final low = view - zoom * (content + slack);
      final high = zoom * slack;
      return (view / 2 - zoom * at).clamp(math.min(low, high), high);
    }

    // (Enlarged along all three axes, the way the viewer itself does it:
    // it reads the zoom back as the largest of the three.)
    return Matrix4.diagonal3Values(zoom, zoom, zoom)..setTranslationRaw(
      along(_space.width, _scene.width, _slack.dx, focus.dx),
      along(_space.height, _scene.height, _slack.dy, focus.dy),
      0,
    );
  }

  /// The zoom and the point of the scene in the middle of the opening.
  (double, Offset) get _viewNow {
    final window = _window!;
    return (window.zoom, window.sceneInView.center);
  }

  /// The view a game starts with: the whole board if it fits, otherwise
  /// the ship in the middle at life size.
  (double, Offset) get _startView {
    if (_mode != _Mode.roaming) return (1, _scene.center(Offset.zero));
    final board = _board;
    final ship = MinefieldBoard.cellCenter(
      board,
      MinefieldView.panCell,
      board.ship[board.ship.length ~/ 2],
    );
    return (1, ship + _window!.origin);
  }

  (double, Offset) get _wholeView => (_least, _scene.center(Offset.zero));

  /// True if the view is zoomed out as far as it goes.
  bool get _showsWhole => _window!.zoom <= _least * 1.03;

  /// Sets up the pan and zoom for a new layout, at the start view.
  SeaWindow _layOut({
    required _Mode mode,
    required Size space,
    required Size scene,
    required Offset origin,
    required double least,
    required double most,
  }) {
    final key = (mode, space, scene, _board);
    final old = _window;
    if (old != null && key == _laidOutFor) return old;
    _laidOutFor = key;
    _glide.stop();
    _drop(old);
    _mode = mode;
    _space = space;
    _scene = scene;
    _least = least;
    _most = most;
    // Zoomed all the way out, a scene of another shape than the opening
    // leaves room at two of its sides.
    _slack = Offset(
      math.max(0, space.width / least - scene.width) / 2,
      math.max(0, space.height / least - scene.height) / 2,
    );
    final window = SeaWindow(TransformationController())
      ..viewport = space
      ..origin = origin
      ..roams = mode == _Mode.roaming;
    _window = window;
    final (zoom, focus) = _startView;
    window.transform
      ..value = _matrixFor(zoom, focus)
      ..addListener(_onTransform);
    _beforeBlast = null;
    _tooSmall = false;
    _syncControlsSoon();
    return window;
  }

  // ---- Moving -------------------------------------------------------------------

  /// Goes to [view]: gliding, or at once for players who asked for less
  /// motion.
  void _goTo((double, Offset) view, {bool glide = true}) {
    final window = _window;
    if (window == null || _mode == _Mode.whole) return;
    final zoom = view.$1.clamp(_least, _most);
    _glide.stop();
    if (!glide || _still) {
      window.zooming.value = false;
      window.transform.value = _matrixFor(zoom, view.$2);
      return;
    }
    _glideFrom = _viewNow;
    _glideTo = (zoom, view.$2);
    window.zooming.value = true;
    _glide.forward(from: 0).whenComplete(() {
      if (mounted) _window?.zooming.value = false;
    });
  }

  void _onGlide() {
    final window = _window;
    if (window == null) return;
    final t = Curves.easeInOutCubic.transform(_glide.value);
    final (fromZoom, fromFocus) = _glideFrom;
    final (toZoom, toFocus) = _glideTo;
    window.transform.value = _matrixFor(
      // Zoom evenly: each step enlarges by the same share.
      fromZoom * math.pow(toZoom / fromZoom, t),
      Offset.lerp(fromFocus, toFocus, t)!,
    );
  }

  /// The view button was pressed.
  void _onViewButton() {
    final action = widget.controls?.action;
    if (action == null) return;
    _moved = true;
    _goTo(action == SeaViewAction.showWhole ? _wholeView : _startView);
  }

  /// A tap on a sea zoomed out too far to hit a cell: zooms in there.
  void _zoomInAt(Offset onBoard) {
    final window = _window;
    if (window == null) return;
    _moved = true;
    _goTo((1, onBoard + window.origin));
  }

  void _onTransform() {
    _syncControls();
    final window = _window;
    if (window == null || _mode != _Mode.roaming) return;
    final tooSmall = _tooSmallAt(window.zoom);
    if (tooSmall != _tooSmall && mounted) {
      setState(() => _tooSmall = tooSmall);
    }
  }

  bool _tooSmallAt(double zoom) =>
      MinefieldView.panCell * zoom <
      (_mouse ? MinefieldBoard.minClickCell : MinefieldBoard.minTapCell) - 0.01;

  /// A mouse is being used (only a mouse hovers). It can point at much
  /// smaller cells than a finger can.
  void _onMouse() {
    final window = _window;
    if (_mouse || window == null) return;
    window.lastKind = PointerDeviceKind.mouse;
    setState(() {
      _mouse = true;
      _tooSmall = _mode == _Mode.roaming && _tooSmallAt(window.zoom);
    });
  }

  void _syncControls() {
    final controls = widget.controls;
    if (controls == null) return;
    final SeaViewAction? action;
    if (_mode == _Mode.whole || _window == null) {
      action = null;
    } else if (!_showsWhole) {
      action = SeaViewAction.showWhole;
    } else {
      // (A board that fits whole has nowhere else to go back to.)
      action = _mode == _Mode.roaming ? SeaViewAction.backToShip : null;
    }
    controls._set(action, action == null ? null : _onViewButton);
  }

  /// (Listeners must not be told in the middle of a build.)
  void _syncControlsSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncControls();
    });
  }

  /// Follows the game: the whole sea when the field goes up or is
  /// cleared, back to where the player was when the ship is repaired, the
  /// ship when the board is started again, and wherever a sonar scan
  /// cleared water out of view.
  void _onGame() {
    final event = _c.lastEvent;
    if (event == null || event.serial == _seenSerial) return;
    _seenSerial = event.serial;
    final window = _window;
    if (window == null || _mode == _Mode.whole) return;
    switch (event.kind) {
      case BoardEventKind.exploded:
        _beforeBlast = _viewNow;
        if (!_still) _goTo(_wholeView);
      case BoardEventKind.won:
        if (!_still) _goTo(_wholeView);
      case BoardEventKind.repaired:
        final back = _beforeBlast;
        _beforeBlast = null;
        if (back != null) _goTo(back);
      case BoardEventKind.restarted:
        _beforeBlast = null;
        _goTo(_startView);
      case BoardEventKind.opened:
        final origin = event.origin;
        if (origin == null) return;
        final cell = _mode == _Mode.roaming
            ? MinefieldView.panCell
            : _scene.width / _board.columns;
        final at =
            MinefieldBoard.cellCenter(_board, cell, origin) + window.origin;
        // (Only water opened well out of view: a sonar scan elsewhere.
        // A tap at the very edge of the view does not move it.)
        if (!window.sceneInView.inflate(cell).contains(at)) {
          _goTo((window.zoom, at));
        }
    }
  }

  // ---- Building -------------------------------------------------------------------

  Widget _viewer({
    required SeaWindow window,
    required bool constrained,
    required Widget child,
    Key? key,
  }) {
    return Listener(
      onPointerDown: (event) {
        window.fingerDown(event.kind);
        if (event.kind == PointerDeviceKind.mouse) _onMouse();
      },
      onPointerUp: (_) => window.fingerUp(),
      onPointerCancel: (_) => window.fingerUp(),
      onPointerHover: (_) => _onMouse(),
      child: InteractiveViewer(
        key: key,
        constrained: constrained,
        transformationController: window.transform,
        minScale: _least,
        maxScale: _most,
        boundaryMargin: EdgeInsets.symmetric(
          horizontal: _slack.dx,
          vertical: _slack.dy,
        ),
        onInteractionStart: (_) {
          // A finger takes over from a glide.
          if (_glide.isAnimating) {
            _glide.stop();
            window.zooming.value = false;
          }
          if (!_moved) setState(() => _moved = true);
        },
        onInteractionUpdate: (details) {
          if (details.pointerCount > 1 || details.scale != 1) {
            window.zooming.value = true;
          }
        },
        onInteractionEnd: (_) => window.zooming.value = false,
        child: child,
      ),
    );
  }

  /// A few words over the bottom of a sea that is moved around: how to
  /// move it, until the player has; and what a tap does while the cells
  /// are too small to hit.
  Widget _hint() {
    final String? text;
    if (_tooSmall) {
      text = _mouse ? 'Click the sea to zoom in' : 'Tap the sea to zoom in';
    } else if (!_moved) {
      text = 'Drag to look around · pinch to zoom';
    } else {
      text = null;
    }
    return Positioned(
      left: 0,
      right: 0,
      bottom: 8,
      child: IgnorePointer(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: text == null || _c.game.isOver ? 0 : 1,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  text ?? '',
                  key: const ValueKey('sea-hint'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    return LayoutBuilder(
      builder: (context, constraints) {
        final space = constraints.biggest;
        final fit = MinefieldView.fitCell(board, space);
        if (fit != null) {
          final sea = MinefieldBoard.sizeFor(board, fit);
          final cover = Size(
            math.min(
              space.width,
              math.max(sea.width, MinefieldView.minCoverWidth),
            ),
            math.min(
              space.height,
              math.max(sea.height, MinefieldView.minCoverHeight),
            ),
          );
          final zoomable = fit < MinefieldView.zoomableBelow;
          SeaWindow? window;
          if (zoomable) {
            window = _layOut(
              mode: _Mode.zoomable,
              space: sea,
              scene: sea,
              origin: Offset.zero,
              least: 1,
              most: math.max(
                1,
                MinefieldView.panCell * MinefieldView.maxZoom / fit,
              ),
            );
          } else {
            _mode = _Mode.whole;
            _laidOutFor = null;
            _syncControlsSoon();
          }
          final seaBoard = MinefieldBoard(
            controller: widget.controller,
            cellSize: fit,
            window: window,
            onBlastDone: widget.onBlastDone,
            onAllClearDone: widget.onAllClearDone,
          );
          return Stack(
            children: [
              Center(
                // The islands around the sea stay off the board.
                child: SceneryKeepClear(
                  covers: true,
                  child: SizedBox.fromSize(
                    size: sea,
                    child: window == null
                        ? seaBoard
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(
                              math.min(14, fit * 0.4),
                            ),
                            child: _viewer(
                              key: const ValueKey('minefield-zoom'),
                              window: window,
                              constrained: true,
                              child: seaBoard,
                            ),
                          ),
                  ),
                ),
              ),
              for (final overlay in widget.overlays)
                Center(
                  child: SizedBox.fromSize(size: cover, child: overlay),
                ),
            ],
          );
        }

        // Too big for this screen: a sea to move around in, with a strip
        // of open water and islands round it.
        const cell = MinefieldView.panCell;
        final shore = MinefieldView.shoreFor(board);
        final sea = MinefieldBoard.sizeFor(board, cell);
        final scene = Size(sea.width + shore * 2, sea.height + shore * 2);
        final whole = math.min(
          space.width / scene.width,
          space.height / scene.height,
        );
        final window = _layOut(
          mode: _Mode.roaming,
          space: space,
          scene: scene,
          origin: Offset(shore, shore),
          least: math.min(1, whole),
          most: MinefieldView.maxZoom,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: SceneryKeepClear(
                covers: true,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  // (Open sea shows past the edges of the scene.)
                  child: ColoredBox(
                    color: NavalPalette.of(CalmColors.of(context)).openSea,
                    child: _viewer(
                      key: const ValueKey('minefield-pan'),
                      window: window,
                      constrained: false,
                      child: SceneryBackdrop(
                        seed: islandSeed(board),
                        moving:
                            !widget.controller.isPaused &&
                            !widget.controller.game.isOver,
                        // Its edges are not the edges of the screen.
                        runsOffEdges: false,
                        // The longer the shore, the more islands on it.
                        most: math.max(
                          Archipelago.most,
                          ((scene.width + scene.height) / 95).round(),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(shore),
                          child: SceneryKeepClear(
                            covers: true,
                            child: MinefieldBoard(
                              controller: widget.controller,
                              cellSize: cell,
                              window: window,
                              onTooSmallToTap: _zoomInAt,
                              onBlastDone: widget.onBlastDone,
                              onAllClearDone: widget.onAllClearDone,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _hint(),
            for (final overlay in widget.overlays)
              Positioned.fill(child: overlay),
          ],
        );
      },
    );
  }
}
