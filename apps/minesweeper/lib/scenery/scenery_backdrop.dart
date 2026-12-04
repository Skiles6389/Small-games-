import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/mine_board.dart';
import '../widgets/naval_art.dart';
import 'archipelago.dart';
import 'island_art.dart';

/// Puts a sea with tropical islands behind [child], in whatever room
/// [child] leaves.
///
/// The islands never lie under anything wrapped in a [SceneryKeepClear]
/// (the board, the counter, the buttons): where those are is read off the
/// finished layout, so it holds on every screen size and whatever the
/// layout does. Which islands, and what they look like, comes from
/// [seed].
///
/// Nearly all of it stands still, and is drawn once and kept as a picture
/// (see [IslandArt.paintStill]). The surf and the gulls move while
/// [moving] is true, unless the player asked for less motion.
class SceneryBackdrop extends StatefulWidget {
  const SceneryBackdrop({
    super.key,
    required this.seed,
    required this.child,
    this.moving = true,
    this.alsoClear,
    this.runsOffEdges = true,
    this.fillsWindow = false,
    this.most = Archipelago.most,
  });

  final int seed;
  final Widget child;
  final bool moving;

  /// More rectangles to keep clear, given the size of the backdrop.
  final List<Rect> Function(Size size)? alsoClear;

  /// Whether islands may lie half out of the picture at its sides and
  /// bottom (where those are edges of the window). False for a backdrop
  /// whose edges can be seen.
  final bool runsOffEdges;

  /// True if every edge of the backdrop is an edge of the window. A
  /// backdrop under a top bar is not: its islands do not run off the top.
  final bool fillsWindow;

  /// The most islands there may be (see [Archipelago.most]).
  final int most;

  @override
  State<SceneryBackdrop> createState() => SceneryBackdropState();
}

class SceneryBackdropState extends State<SceneryBackdrop>
    with SingleTickerProviderStateMixin {
  final _registry = _SceneryRegistry();
  final _canvasKey = GlobalKey();
  late final SeaClock _sea = SeaClock(this);
  bool _still = false;

  // The picture of everything that stands still (in as many pieces as
  // it takes to leave out what is hidden), and what it was made for.
  List<(ui.Image, Rect)> _pieces = const [];
  Archipelago? _plan;
  List<Object?> _madeFor = const [];

  /// The part of the picture that is always hidden (by the board), and so
  /// is not worth drawing.
  Rect? _hidden;

  /// The islands now on screen. Tests check them against the layout.
  @visibleForTesting
  Archipelago? get plan => _plan;

  /// How long the surf and the gulls have been moving, in seconds.
  @visibleForTesting
  double get time => _sea.time.value;

  /// Where this backdrop is on the screen (the islands of [plan] are
  /// placed from its top left corner).
  @visibleForTesting
  Rect get area {
    final box = _canvasKey.currentContext!.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _sea.run(widget.moving && !_still);
  }

  @override
  void didUpdateWidget(SceneryBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sea.run(widget.moving && !_still);
  }

  @override
  void dispose() {
    _sea.dispose();
    _dropPieces();
    super.dispose();
  }

  void _dropPieces() {
    for (final (image, _) in _pieces) {
      image.dispose();
    }
    _pieces = const [];
  }

  /// The rectangles to keep clear, as the layout has them right now, in
  /// the backdrop's own coordinates.
  List<Rect> _keepClear(RenderBox canvas) {
    Rect place(RenderBox box) => MatrixUtils.transformRect(
      box.getTransformTo(canvas),
      Offset.zero & box.size,
    );
    final rects = <Rect>[
      for (final box in _registry.boxes)
        if (box.attached && box.hasSize) place(box),
      ...?widget.alsoClear?.call(canvas.size),
    ];
    // The biggest thing that hides what is behind it, less a rim for its
    // rounded corners and for the shaking of an explosion.
    _hidden = null;
    for (final box in _registry.boxes) {
      if (!box.covers || !box.attached || !box.hasSize) continue;
      final inside = place(box).deflate(SceneryKeepClear.rim);
      if (inside.width <= 0 || inside.height <= 0) continue;
      final best = _hidden;
      if (best == null ||
          inside.width * inside.height > best.width * best.height) {
        _hidden = inside;
      }
    }
    // Half pixels of difference between two layouts are not worth new
    // islands.
    double snap(double v) => (v * 2).roundToDouble() / 2;
    return [
      for (final rect in rects)
        Rect.fromLTRB(
          snap(rect.left),
          snap(rect.top),
          snap(rect.right),
          snap(rect.bottom),
        ),
    ]..sort((a, b) {
      final byTop = a.top.compareTo(b.top);
      return byTop != 0 ? byTop : a.left.compareTo(b.left);
    });
  }

  /// The picture of the still scenery for this layout: made on the first
  /// call, and again only if the layout, the board or the colors change.
  ///
  /// The part that is always hidden (see [_hidden]) is left out: where
  /// there is one, the picture is the four strips round it. Their pixels
  /// then all go on scenery that shows, which keeps the islands round a
  /// very big sea sharp.
  List<(ui.Image, Rect)> _pictureFor(
    Size size,
    NavalPalette palette,
    int paletteId,
    double pixelRatio,
    Size window,
  ) {
    final canvas = _canvasKey.currentContext!.findRenderObject()! as RenderBox;
    final keepClear = _keepClear(canvas);
    // Islands may lie half out of the picture, but only past an edge of
    // the window itself.
    final atSides = size.width >= window.width - 0.5;
    final spill = math.min(70.0, size.shortestSide * 0.16);
    final edges = !widget.runsOffEdges
        ? EdgeInsets.zero
        : EdgeInsets.fromLTRB(
            atSides ? spill : 0,
            widget.fillsWindow ? spill : 0,
            atSides ? spill : 0,
            spill,
          );
    final madeFor = <Object?>[
      size,
      pixelRatio,
      widget.seed,
      paletteId,
      edges,
      widget.most,
      ...keepClear,
    ];
    if (_pieces.isNotEmpty && _same(madeFor, _madeFor)) return _pieces;

    final plan = Archipelago.plan(
      size: size,
      keepClear: keepClear,
      seed: widget.seed,
      spill: edges,
      most: widget.most,
    );
    final recorder = ui.PictureRecorder();
    IslandArt.paintStill(Canvas(recorder), size, plan, palette);
    final recorded = recorder.endRecording();
    final whole = Offset.zero & size;
    final hidden = _hidden?.intersect(whole);
    final parts = [
      if (hidden == null || hidden.width <= 0 || hidden.height <= 0)
        whole
      else ...[
        Rect.fromLTRB(0, 0, size.width, hidden.top),
        Rect.fromLTRB(0, hidden.bottom, size.width, size.height),
        Rect.fromLTRB(0, hidden.top, hidden.left, hidden.bottom),
        Rect.fromLTRB(hidden.right, hidden.top, size.width, hidden.bottom),
      ],
    ].where((part) => part.width > 0 && part.height > 0).toList();
    // No sharper than the screen, and no more than four million pixels
    // in all, however big the window is.
    final area = parts.fold(0.0, (sum, part) => sum + part.width * part.height);
    final scale = math.min(pixelRatio, math.sqrt(4e6 / math.max(1.0, area)));
    _dropPieces();
    _pieces = [
      // (A long strip is cut into lengths: no picture is longer than
      // [longestPiece] pixels, which every phone can hold.)
      for (final part in parts.expand((part) => _lengths(part, scale)))
        () {
          final piece = ui.PictureRecorder();
          Canvas(piece)
            ..scale(scale)
            ..translate(-part.left, -part.top)
            ..drawPicture(recorded);
          final drawn = piece.endRecording();
          final width = (part.width * scale).ceil();
          final height = (part.height * scale).ceil();
          final image = drawn.toImageSync(width, height);
          drawn.dispose();
          return (
            image,
            Rect.fromLTWH(part.left, part.top, width / scale, height / scale),
          );
        }(),
    ];
    recorded.dispose();
    _plan = plan;
    _madeFor = madeFor;
    return _pieces;
  }

  /// The most pixels along one side of a piece of the picture. (Every
  /// phone's graphics chip can hold a picture this size; not every one
  /// can hold a bigger one.)
  static const longestPiece = 2048;

  /// [part] cut across into pieces no longer than [longestPiece] pixels
  /// at [scale] pixels per logical pixel.
  static Iterable<Rect> _lengths(Rect part, double scale) sync* {
    final across = (part.width * scale / longestPiece).ceil();
    final down = (part.height * scale / longestPiece).ceil();
    for (var row = 0; row < down; row++) {
      for (var column = 0; column < across; column++) {
        yield Rect.fromLTRB(
          part.left + part.width * column / across,
          part.top + part.height * row / down,
          part.left + part.width * (column + 1) / across,
          part.top + part.height * (row + 1) / down,
        );
      }
    }
  }

  static bool _same(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return _SceneryScope(
      registry: _registry,
      // No layer of its own: it is painted again whenever anything on the
      // screen with it is laid out afresh, which is when the islands may
      // have to move.
      child: CustomPaint(
        key: _canvasKey,
        painter: _SceneryPainter(
          state: this,
          palette: NavalPalette.of(colors),
          paletteId: Object.hash(
            colors.background,
            colors.surface,
            colors.accent,
          ),
          pixelRatio: MediaQuery.devicePixelRatioOf(context),
          window: MediaQuery.sizeOf(context),
          repaint: _sea.time,
        ),
        child: widget.child,
      ),
    );
  }
}

class _SceneryPainter extends CustomPainter {
  _SceneryPainter({
    required this.state,
    required this.palette,
    required this.paletteId,
    required this.pixelRatio,
    required this.window,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final SceneryBackdropState state;
  final NavalPalette palette;
  final int paletteId;
  final double pixelRatio;
  final Size window;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final pieces = state._pictureFor(
      size,
      palette,
      paletteId,
      pixelRatio,
      window,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    // Only the parts that can be seen: on most screens the board hides
    // more than half of the sea behind it.
    final paint = Paint()..filterQuality = FilterQuality.low;
    for (final (image, place) in pieces) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        place,
        paint,
      );
    }
    IslandArt.paintLive(canvas, state._plan!, palette, state._sea.time.value);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SceneryPainter old) => true;
}

/// The sea and islands to either side of the game in a window that is
/// wider than the game's column (a tablet, a desktop browser). In a
/// narrower window it is nothing at all.
class IslandSurround extends StatelessWidget {
  const IslandSurround({super.key});

  /// The room there has to be on each side before islands are worth it.
  static const narrowest = 40.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = (constraints.maxWidth - CalmGameApp.columnWidth) / 2;
        if (side < narrowest) return const SizedBox.shrink();
        return ExcludeSemantics(
          child: SceneryBackdrop(
            seed: stableHash('islands/around'),
            fillsWindow: true,
            // The game itself is in the middle.
            alsoClear: (size) => [
              Rect.fromCenter(
                center: size.center(Offset.zero),
                width: CalmGameApp.columnWidth + 8,
                height: size.height,
              ),
            ],
            child: const SizedBox.expand(),
          ),
        );
      },
    );
  }
}

/// Which islands lie round [board]: a different group for every board,
/// and the same for everyone who plays that board.
int islandSeed(MineBoard board) => stableHash('islands/${board.seed}');

/// Marks [child] as something the scenery of the [SceneryBackdrop] above
/// it must never lie under. It changes nothing about [child] itself, and
/// does nothing where there is no backdrop.
///
/// [covers] says that [child] hides everything behind it, apart from a
/// [rim] round its edge: the backdrop then does not draw what is under
/// it at all.
class SceneryKeepClear extends SingleChildRenderObjectWidget {
  const SceneryKeepClear({super.key, this.covers = false, super.child});

  final bool covers;

  /// How far inside a covering child its edge may still show what is
  /// behind (rounded corners; a board shaking in an explosion).
  static const rim = 16.0;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeepClear(_SceneryScope.maybeOf(context))..covers = covers;

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderKeepClear)
      ..registry = _SceneryScope.maybeOf(context)
      ..covers = covers;
  }
}

class _SceneryRegistry {
  final Set<_RenderKeepClear> boxes = {};
}

class _SceneryScope extends InheritedWidget {
  const _SceneryScope({required this.registry, required super.child});

  final _SceneryRegistry registry;

  static _SceneryRegistry? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SceneryScope>()?.registry;

  @override
  bool updateShouldNotify(_SceneryScope old) => old.registry != registry;
}

class _RenderKeepClear extends RenderProxyBox {
  _RenderKeepClear(this._registry);

  _SceneryRegistry? _registry;
  bool covers = false;

  set registry(_SceneryRegistry? value) {
    if (value == _registry) return;
    _registry?.boxes.remove(this);
    _registry = value;
    if (attached) value?.boxes.add(this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _registry?.boxes.add(this);
  }

  @override
  void detach() {
    _registry?.boxes.remove(this);
    super.detach();
  }
}
