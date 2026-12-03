import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/mine_board.dart';
import '../game/game_controller.dart';
import '../game/mine_game.dart';
import 'naval_art.dart';

/// The sea: deep water, cleared water with sonar numbers, buoys, the ship
/// in the middle and, when it goes wrong, the mines.
///
/// A tap sweeps (or drops a buoy in buoy mode), a long press always drops
/// or lifts a buoy. The board draws itself at [cellSize] per cell and
/// plays the animations for whatever the controller reports: water
/// opening outwards, a sonar pulse, the chain of explosions, the repair
/// and the all-clear.
///
/// It is drawn in two layers. The sea itself (tiles, numbers) only changes
/// when the game does, so it is drawn once into a picture and that picture
/// is shown until the next change. Everything that moves (light on the
/// water, the ship, buoys, explosions) is drawn on top of it every frame.
/// That keeps a moving sea cheap: a frame is one picture plus the few
/// things that move, not hundreds of tiles and numbers.
class MinefieldBoard extends StatefulWidget {
  const MinefieldBoard({
    super.key,
    required this.controller,
    required this.cellSize,
    this.onBlastDone,
    this.onAllClearDone,
    this.keepSeaAsPicture = true,
  });

  final GameController controller;
  final double cellSize;

  /// Whether the sea is kept as a ready-made picture between changes (see
  /// the class comment). Switched off where the board can be zoomed, so
  /// the numbers stay sharp when it is enlarged.
  final bool keepSeaAsPicture;

  /// Called when the chain of explosions has played out.
  final VoidCallback? onBlastDone;

  /// Called when the all-clear after a win has played out.
  final VoidCallback? onAllClearDone;

  /// How long a finger must rest on a cell to drop a buoy. Shorter than
  /// the usual long press, so marking mines keeps pace with sweeping.
  static const longPressDuration = Duration(milliseconds: 250);

  /// The whole explosion, from the first mine to the smoking wreck.
  static const blastDuration = Duration(milliseconds: 1900);

  /// The middle of cell [i], measured from the board's top left corner.
  static Offset cellCenter(MineBoard board, double cellSize, int i) => Offset(
    (board.columnOf(i) + 0.5) * cellSize,
    (board.rowOf(i) + 0.5) * cellSize,
  );

  static Size sizeFor(MineBoard board, double cellSize) =>
      Size(board.columns * cellSize, board.rows * cellSize);

  @override
  State<MinefieldBoard> createState() => _MinefieldBoardState();
}

class _MinefieldBoardState extends State<MinefieldBoard>
    with TickerProviderStateMixin {
  GameController get _c => widget.controller;
  MineGame get _game => _c.game;
  MineBoard get _board => _game.board;

  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );

  /// The sonar pulse that spreads from the ship.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
    value: 1,
  );

  /// The small ripple where the player swept.
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    value: 1,
  );
  late final AnimationController _blast = AnimationController(
    vsync: this,
    duration: MinefieldBoard.blastDuration,
  );
  late final AnimationController _repair = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late final AnimationController _allClear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );

  /// The ready-made picture of the sea, and whether it is out of date.
  ui.Image? _seaPicture;
  bool _seaChanged = true;
  final ValueNotifier<int> _seaVersion = ValueNotifier(0);

  /// The game (or a color, or a size) changed: draw the sea afresh.
  void _seaNeedsDrawing() {
    _seaChanged = true;
    _seaVersion.value++;
  }

  /// Mines drawn once and stamped wherever one is needed (there can be
  /// forty on screen while the field goes up).
  final Map<bool, ui.Image> _mineStamps = {};
  double _mineStampSize = 0;
  int _mineStampPalette = 0;

  /// The ship drawn once, afloat (with or without her repair plate) and
  /// wrecked, so that bobbing costs one picture a frame.
  final Map<(bool, bool), ui.Image> _shipStamps = {};
  double _shipStampWidth = 0;

  /// Counts the seconds the sea has been moving (0 while it is still).
  late final SeaClock _sea = SeaClock(this);
  ValueNotifier<double> get _time => _sea.time;

  /// How far (in cells) each cell of the water that is opening right now
  /// is from where it started.
  Map<int, double> _revealDistance = const {};
  double _revealReach = 1;

  /// Where the last sweep was (in cells), for its ripple.
  Offset _rippleCenter = Offset.zero;

  /// When each mine goes off during the chain explosion (0-1).
  Map<int, double> _blastDelay = const {};

  int _seenSerial = 0;
  int _seenSeconds = 0;
  bool _still = false;
  bool _opened = false;
  final Map<String, TextPainter> _digits = {};

  @override
  void initState() {
    super.initState();
    _seenSerial = _c.lastEvent?.serial ?? 0;
    _seenSeconds = _game.elapsedSeconds;
    _c.addListener(_onGameChanged);
    // The sea is drawn afresh whenever the game changes or water opens.
    _reveal.addListener(_seaNeedsDrawing);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // People who asked for less motion (on their phone or in Settings) get
    // a still sea and no animations.
    _still = MediaQuery.disableAnimationsOf(context);
    if (!_opened) {
      _opened = true;
      // A fresh board: the clear water spreads out from the ship.
      if (!_still && !_game.isOver && _game.elapsedSeconds == 0) {
        _spread(_board.opening, from: null);
        _pulse.forward(from: 0);
      }
    }
    _syncSwell();
  }

  @override
  void didUpdateWidget(MinefieldBoard old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onGameChanged);
      _c.addListener(_onGameChanged);
      _seenSerial = _c.lastEvent?.serial ?? 0;
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onGameChanged);
    _seaPicture?.dispose();
    _seaVersion.dispose();
    _dropMineStamps();
    _dropShipStamps();
    _sea.dispose();
    _reveal.dispose();
    _pulse.dispose();
    _ripple.dispose();
    _blast.dispose();
    _repair.dispose();
    _allClear.dispose();
    for (final painter in _digits.values) {
      painter.dispose();
    }
    super.dispose();
  }

  // ---- The moving sea ------------------------------------------------------

  /// The sea moves while a game is being played and can be seen, and
  /// through the explosions and the all-clear. It stops when the game is
  /// paused or over (the board is covered then), and for players who asked
  /// for less motion.
  bool get _seaMoves {
    if (!NavalMotion.ambient || _still) return false;
    if (_blast.isAnimating || _allClear.isAnimating) return true;
    return !_c.isPaused && !_game.isOver;
  }

  void _syncSwell() => _sea.run(_seaMoves);

  /// The middle of the ship, in cells.
  Offset get _shipCenter {
    final middle = _board.ship[_board.ship.length ~/ 2];
    return Offset(_board.columnOf(middle) + 0.5, _board.rowOf(middle) + 0.5);
  }

  Offset _cellMiddle(int i) =>
      Offset(_board.columnOf(i) + 0.5, _board.rowOf(i) + 0.5);

  void _dropMineStamps() {
    for (final stamp in _mineStamps.values) {
      stamp.dispose();
    }
    _mineStamps.clear();
  }

  /// A mine as a ready-made picture, [extent] logical pixels square.
  ui.Image _mineStamp(
    NavalPalette p,
    double extent,
    double pixelRatio, {
    required bool hot,
  }) {
    final paletteId = Object.hash(p.sonar, p.text, p.danger);
    if (_mineStampSize != extent * pixelRatio ||
        _mineStampPalette != paletteId) {
      _dropMineStamps();
      _mineStampSize = extent * pixelRatio;
      _mineStampPalette = paletteId;
    }
    return _mineStamps[hot] ??= () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(pixelRatio);
      NavalArt.paintMine(
        canvas,
        Offset(extent / 2, extent * 0.44),
        extent * 0.24,
        p,
        hot: hot,
      );
      final picture = recorder.endRecording();
      final pixels = (extent * pixelRatio).ceil();
      final image = picture.toImageSync(pixels, pixels);
      picture.dispose();
      return image;
    }();
  }

  void _dropShipStamps() {
    for (final stamp in _shipStamps.values) {
      stamp.dispose();
    }
    _shipStamps.clear();
  }

  /// The ship (all but her radar and lights) as a ready-made picture,
  /// [size] logical pixels.
  ui.Image _shipStamp(
    NavalPalette p,
    Size size,
    double pixelRatio, {
    required bool patched,
    required bool wrecked,
  }) {
    if (_shipStampWidth != size.width * pixelRatio) {
      _dropShipStamps();
      _shipStampWidth = size.width * pixelRatio;
    }
    return _shipStamps[(patched, wrecked)] ??= () {
      final recorder = ui.PictureRecorder();
      NavalArt.paintShipStill(
        Canvas(recorder)..scale(pixelRatio),
        Offset.zero & size,
        p,
        patched: patched,
        wrecked: wrecked,
      );
      final picture = recorder.endRecording();
      final image = picture.toImageSync(
        (size.width * pixelRatio).ceil(),
        (size.height * pixelRatio).ceil(),
      );
      picture.dispose();
      return image;
    }();
  }

  void _onGameChanged() {
    _seaNeedsDrawing();
    final event = _c.lastEvent;
    if (event != null && event.serial != _seenSerial) {
      _seenSerial = event.serial;
      _play(event);
    }
    // Every few seconds the ship pings its sonar, while a game is on.
    final seconds = _game.elapsedSeconds;
    if (seconds != _seenSeconds) {
      _seenSeconds = seconds;
      if (!_still &&
          !_c.isPaused &&
          !_game.isOver &&
          seconds % 7 == 0 &&
          !_pulse.isAnimating) {
        _pulse.forward(from: 0);
      }
    }
    _syncSwell();
  }

  void _play(BoardEvent event) {
    switch (event.kind) {
      case BoardEventKind.opened:
        if (_still) return;
        _spread(event.cells, from: event.origin);
        if (event.origin != null) {
          _rippleCenter = _cellMiddle(event.origin!);
          _ripple.forward(from: 0);
        }
        // Each sweep sends a sonar pulse out from the ship.
        _pulse.forward(from: 0);
      case BoardEventKind.exploded:
        _startBlast(event.origin ?? _game.exploded.first);
      case BoardEventKind.repaired:
        _blast.value = 0;
        _blastDelay = const {};
        if (_still) return;
        _repair.forward(from: 0);
        _pulse.forward(from: 0);
      case BoardEventKind.won:
        if (_still) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onAllClearDone?.call();
          });
          return;
        }
        _allClear.forward(from: 0).whenComplete(() {
          if (!mounted) return;
          _syncSwell();
          widget.onAllClearDone?.call();
        });
      case BoardEventKind.restarted:
        _blast.value = 0;
        _blastDelay = const {};
        _allClear.value = 0;
        _repair.value = 1;
        if (_still) return;
        _spread(_board.opening, from: null);
        _pulse.forward(from: 0);
    }
  }

  /// Lets [cells] fade in as clear water, nearest first. [from] is the
  /// cell it started at (null = the ship).
  void _spread(List<int> cells, {required int? from}) {
    final distances = <int, double>{};
    var reach = 1.0;
    for (final cell in cells) {
      final d = from == null
          ? _board.distanceFromShip(cell).toDouble()
          : (_cellMiddle(cell) - _cellMiddle(from)).distance;
      distances[cell] = d;
      if (d > reach) reach = d;
    }
    _revealDistance = distances;
    _revealReach = reach;
    _reveal.forward(from: 0);
  }

  /// The whole field goes up: every mine explodes in turn, rippling out
  /// from the one that was hit, and the ship is lost.
  void _startBlast(int origin) {
    final start = _cellMiddle(origin);
    final mines = [
      for (var i = 0; i < _board.cells; i++)
        if (_board.mines[i]) i,
    ];
    var farthest = 1.0;
    final distances = <int, double>{};
    for (final mine in mines) {
      final d = (_cellMiddle(mine) - start).distance;
      distances[mine] = d;
      if (d > farthest) farthest = d;
    }
    _blastDelay = {
      for (final mine in mines)
        mine: _LifePainter.chainLength * distances[mine]! / farthest,
    };
    if (_still) {
      _blast.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onBlastDone?.call();
      });
      return;
    }
    _blast.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      _syncSwell();
      widget.onBlastDone?.call();
    });
    _syncSwell();
  }

  int? _cellAt(Offset position) {
    final column = (position.dx / widget.cellSize).floor();
    final row = (position.dy / widget.cellSize).floor();
    if (column < 0 || column >= _board.columns) return null;
    if (row < 0 || row >= _board.rows) return null;
    return row * _board.columns + column;
  }

  TextPainter _digit(int number, double fontSize, Color color) {
    final key = '$number/${fontSize.toStringAsFixed(1)}/${color.toARGB32()}';
    return _digits[key] ??= TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: color,
          height: 1,
          // A dark edge so the digit stands clear of bright water, and
          // over it a soft glow, like a reading on a sonar screen.
          shadows: [
            Shadow(
              color: const Color(0xFF04101E).withValues(alpha: 0.6),
              blurRadius: 2.5,
              offset: const Offset(0, 0.8),
            ),
            Shadow(color: color.withValues(alpha: 0.4), blurRadius: 6),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  /// The shake while the field goes up: strong at first, then settling,
  /// with a second jolt when the ship itself goes.
  Offset get _shake {
    final t = _blast.value / _LifePainter.shakeEnd;
    if (_still || !_blast.isAnimating || t <= 0 || t >= 1) return Offset.zero;
    final jolt = _blast.value > _LifePainter.shipBurstStart ? 1.25 : 0.8;
    final strength = 8 * jolt * math.pow(1 - t, 1.2).toDouble();
    return Offset(
      math.sin(t * 131) * strength,
      math.cos(t * 97) * strength * 0.8,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final palette = NavalPalette.of(colors);
    final larger = CalmTextScale.isLarger(context);
    final size = MinefieldBoard.sizeFor(_board, widget.cellSize);
    // Colors or sizes may have changed: draw the sea afresh.
    _seaChanged = true;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final board = RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (recognizer) => recognizer
                ..onTapUp = (details) {
                  final cell = _cellAt(details.localPosition);
                  if (cell != null) _c.tap(cell);
                }
                // With a mouse, the right button drops a buoy.
                ..onSecondaryTapUp = (details) {
                  final cell = _cellAt(details.localPosition);
                  if (cell != null) _c.longPress(cell);
                },
            ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: MinefieldBoard.longPressDuration,
              ),
              (recognizer) => recognizer.onLongPressStart = (details) {
                final cell = _cellAt(details.localPosition);
                if (cell != null) _c.longPress(cell);
              },
            ),
      },
      // One painter draws the sea (from its ready-made picture), the other
      // everything that moves on top of it.
      child: CustomPaint(
        size: size,
        painter: _SeaPainter(
          state: this,
          palette: palette,
          cell: widget.cellSize,
          larger: larger,
          pixelRatio: pixelRatio,
          repaint: _seaVersion,
        ),
        foregroundPainter: _LifePainter(
          state: this,
          palette: palette,
          cell: widget.cellSize,
          pixelRatio: pixelRatio,
          repaint: Listenable.merge([
            _c,
            _time,
            _reveal,
            _pulse,
            _ripple,
            _blast,
            _repair,
            _allClear,
          ]),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _blast,
      builder: (context, child) =>
          Transform.translate(offset: _shake, child: child),
      child: SizedBox.fromSize(size: size, child: board),
    );
  }
}

/// What both layers need to know about where things are.
mixin _BoardGeometry on CustomPainter {
  _MinefieldBoardState get state;
  double get cell;

  MineGame get game => state._game;
  MineBoard get board => state._board;

  Rect rectOf(int i) => Rect.fromLTWH(
    board.columnOf(i) * cell,
    board.rowOf(i) * cell,
    cell,
    cell,
  );

  Rect get shipRect {
    final first = rectOf(board.ship.first);
    final last = rectOf(board.ship.last);
    return Rect.fromLTRB(first.left, first.top, last.right, last.bottom);
  }

  RRect outlineOf(Size size) => RRect.fromRectAndRadius(
    Offset.zero & size,
    Radius.circular(math.min(14, cell * 0.4)),
  );

  /// How clear cell [i] looks right now (0 = still deep, 1 = clear), while
  /// newly opened water is spreading.
  double clearness(int i) {
    final t = state._reveal.value;
    if (t >= 1) return 1;
    final distance = state._revealDistance[i];
    if (distance == null) return 1;
    final front = t * (state._revealReach + 2.5);
    return ((front - distance) / 2.5).clamp(0.0, 1.0);
  }
}

/// The sea: deep and cleared water, the numbers and the frame. It changes
/// only when the game does.
class _SeaPainter extends CustomPainter with _BoardGeometry {
  _SeaPainter({
    required this.state,
    required this.palette,
    required this.cell,
    required this.larger,
    required this.pixelRatio,
    required Listenable repaint,
  }) : super(repaint: repaint);

  @override
  final _MinefieldBoardState state;
  final NavalPalette palette;
  @override
  final double cell;
  final bool larger;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    if (!state.widget.keepSeaAsPicture) {
      _paintSea(canvas, size);
      return;
    }
    // Draw the sea into a picture once, then show that picture until the
    // game changes. (Hundreds of tiles and glowing numbers are far more
    // work than one picture, and the layer above repaints many times a
    // second.)
    final width = (size.width * pixelRatio).ceil();
    final height = (size.height * pixelRatio).ceil();
    var picture = state._seaPicture;
    if (state._seaChanged ||
        picture == null ||
        picture.width != width ||
        picture.height != height) {
      final recorder = ui.PictureRecorder();
      _paintSea(Canvas(recorder)..scale(pixelRatio), size);
      final recorded = recorder.endRecording();
      picture?.dispose();
      picture = recorded.toImageSync(width, height);
      recorded.dispose();
      state._seaPicture = picture;
      state._seaChanged = false;
    }
    canvas.drawImageRect(
      picture,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  void _paintSea(Canvas canvas, Size size) {
    final p = palette;
    final outline = outlineOf(size);
    canvas.save();
    canvas.clipRRect(outline);
    canvas.drawRect(Offset.zero & size, Paint()..color = p.abyss);

    final tileRadius = Radius.circular(cell * 0.16);
    final clear = List<double>.generate(
      board.cells,
      (i) => game.revealed[i] ? clearness(i) : 0.0,
    );

    // ---- Deep water: one tile per cell, darker further down ------------
    final deep = Paint();
    final marks = Path();
    for (var i = 0; i < board.cells; i++) {
      if (clear[i] >= 1) continue;
      final rect = rectOf(i);
      deep.color = Color.lerp(
        p.deepWater,
        p.deepWaterLow,
        board.rowOf(i) / (board.rows - 1),
      )!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(0.9), tileRadius),
        deep,
      );
      // Two small wave marks, placed a little differently on each tile.
      for (var k = 0; k < 2; k++) {
        final x = rect.left + cell * (0.2 + 0.36 * scatter(i, k));
        final y = rect.top + cell * (0.3 + 0.4 * k + 0.12 * scatter(i, k + 5));
        final length = cell * 0.26;
        marks
          ..moveTo(x, y)
          ..quadraticBezierTo(
            x + length * 0.25,
            y - cell * 0.07,
            x + length * 0.5,
            y,
          )
          ..quadraticBezierTo(
            x + length * 0.75,
            y + cell * 0.07,
            x + length,
            y,
          );
      }
    }
    canvas.drawPath(
      marks,
      Paint()
        ..color = p.deepMark.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, cell * 0.035)
        ..strokeCap = StrokeCap.round,
    );

    // ---- Cleared water ---------------------------------------------------
    for (var i = 0; i < board.cells; i++) {
      if (clear[i] <= 0) continue;
      canvas.drawRect(
        rectOf(i).inflate(0.3),
        Paint()..color = p.shallowWater.withValues(alpha: clear[i]),
      );
    }

    // The sea is lit around the ship and darker towards the edges.
    final shipCenter = state._shipCenter * cell;
    final reach = math.max(size.width, size.height) * 0.72;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          shipCenter,
          reach,
          [
            p.shallowLight.withValues(alpha: NavalPalette.seaLight),
            Colors.transparent,
            Colors.black.withValues(alpha: NavalPalette.seaShade),
          ],
          const [0, 0.45, 1],
        ),
    );

    // Faint range rings around the ship.
    final ring = Paint()
      ..color = p.sonar.withValues(alpha: 0.075)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final farthest = (size.width + size.height) / 2;
    for (var r = cell * 2.5; r < farthest; r += cell * 2.5) {
      canvas.drawCircle(shipCenter, r, ring);
    }

    // Thin lines between cells of clear water, and a pale edge of foam
    // where clear water meets deep water.
    final line = Paint()
      ..color = p.line.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final shore = Path();
    for (var i = 0; i < board.cells; i++) {
      if (clear[i] < 1) continue;
      final rect = rectOf(i);
      canvas.drawRect(rect, line);
      final column = board.columnOf(i);
      final row = board.rowOf(i);
      bool deepAt(int c, int r) =>
          c >= 0 &&
          c < board.columns &&
          r >= 0 &&
          r < board.rows &&
          clear[r * board.columns + c] < 1;
      if (deepAt(column, row - 1)) {
        shore
          ..moveTo(rect.left, rect.top)
          ..lineTo(rect.right, rect.top);
      }
      if (deepAt(column, row + 1)) {
        shore
          ..moveTo(rect.left, rect.bottom)
          ..lineTo(rect.right, rect.bottom);
      }
      if (deepAt(column - 1, row)) {
        shore
          ..moveTo(rect.left, rect.top)
          ..lineTo(rect.left, rect.bottom);
      }
      if (deepAt(column + 1, row)) {
        shore
          ..moveTo(rect.right, rect.top)
          ..lineTo(rect.right, rect.bottom);
      }
    }
    canvas.drawPath(
      shore,
      Paint()
        ..color = p.foam.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, cell * 0.05)
        ..strokeCap = StrokeCap.round,
    );

    // ---- Sonar numbers ---------------------------------------------------
    final fontSize = cell * (larger ? 0.66 : 0.56);
    final shipCells = board.ship.toSet();
    for (var i = 0; i < board.cells; i++) {
      if (clear[i] <= 0.35 || shipCells.contains(i)) continue;
      final number = game.numberAt(i);
      if (number == 0) continue;
      final painter = state._digit(number, fontSize, p.number(number));
      final rect = rectOf(i);
      if (clear[i] < 1) {
        canvas.saveLayer(
          rect,
          Paint()..color = Colors.white.withValues(alpha: clear[i]),
        );
      }
      painter.paint(
        canvas,
        rect.center - Offset(painter.width / 2, painter.height / 2),
      );
      if (clear[i] < 1) canvas.restore();
    }

    canvas.restore();
    // The frame turns buoy-colored in buoy mode, so the mode is hard to
    // miss.
    canvas.drawRRect(
      outline.deflate(1),
      Paint()
        ..color = state._c.flagMode && !game.isOver ? p.buoyRed : p.frame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_SeaPainter old) => true;

  // ---- For screen readers (and for finding cells in a browser) -------------

  String _describe(int i) {
    final where = 'Row ${board.rowOf(i) + 1}, column ${board.columnOf(i) + 1}';
    if (game.isLost && board.mines[i]) return '$where: mine';
    if (game.flagged[i]) return '$where: buoy';
    if (!game.revealed[i]) return '$where: deep water';
    final number = game.numberAt(i);
    return number == 0 ? '$where: clear water' : '$where: $number';
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final ship = board.ship.toSet();
    return [
      CustomPainterSemantics(
        rect: shipRect,
        properties: SemanticsProperties(
          label: game.isLost ? 'Your ship, lost' : 'Your ship',
          textDirection: TextDirection.ltr,
        ),
      ),
      for (var i = 0; i < board.cells; i++)
        if (!ship.contains(i))
          CustomPainterSemantics(
            rect: rectOf(i),
            properties: SemanticsProperties(
              label: _describe(i),
              textDirection: TextDirection.ltr,
              onTap: () => state._c.tap(i),
              onLongPress: game.revealed[i]
                  ? null
                  : () => state._c.longPress(i),
            ),
          ),
    ];
  };

  @override
  bool shouldRebuildSemantics(_SeaPainter old) => true;
}

/// Everything that moves on the sea: light on the water, sonar pulses, the
/// ship, buoys, mines going up, and the all-clear.
class _LifePainter extends CustomPainter with _BoardGeometry {
  _LifePainter({
    required this.state,
    required this.palette,
    required this.cell,
    required this.pixelRatio,
    required Listenable repaint,
  }) : super(repaint: repaint);

  /// The explosion animation in three parts: the chain of mines (this
  /// share of it), the ship going down, and the smoke clearing.
  static const chainLength = 0.44;
  static const _burstLength = 0.42;
  static const shipBurstStart = 0.5;
  static const _shipBurstLength = 0.46;

  /// When the shaking has died away.
  static const shakeEnd = 0.86;

  @override
  final _MinefieldBoardState state;
  final NavalPalette palette;
  @override
  final double cell;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final time = state._time.value;
    final blastT = state._blast.value;
    final allClear = state._allClear.value;
    final lost = game.isLost;
    final blasting = lost && state._blastDelay.isNotEmpty && blastT < 1;
    final shipCenter = state._shipCenter * cell;

    canvas.save();
    canvas.clipRRect(outlineOf(size));

    _paintLightOnWater(canvas, size, p, time);
    _paintSonar(canvas, size, p, shipCenter);

    // ---- Buoys and mines ---------------------------------------------------
    final allClearReach = (board.rows + board.columns) * 0.5;
    for (var i = 0; i < board.cells; i++) {
      final isMine = board.mines[i];
      final flagged = game.flagged[i];
      if (!isMine && !flagged) continue;
      if (game.revealed[i]) continue;
      final center = rectOf(i).center;
      if (lost && isMine) {
        // Mines show once the chain of explosions reaches them (or at
        // once, if the game was already lost when it was opened).
        final delay = state._blastDelay[i];
        final shown = delay == null || blastT >= 1 || blastT >= delay + 0.03;
        if (shown) {
          final stamp = state._mineStamp(
            p,
            cell,
            pixelRatio,
            hot: game.exploded.contains(i),
          );
          canvas.drawImageRect(
            stamp,
            Rect.fromLTWH(
              0,
              0,
              stamp.width.toDouble(),
              stamp.height.toDouble(),
            ),
            rectOf(i),
            Paint()..filterQuality = FilterQuality.medium,
          );
          continue;
        }
      }
      if (!flagged) continue;
      // On the all-clear each buoy jumps as the sweep passes it.
      var pop = 0.0;
      if (allClear > 0 && allClear < 1) {
        final d = (state._cellMiddle(i) - state._shipCenter).distance;
        pop = ((allClear * 1.7 * (allClearReach + 2) - d) / 2.4).clamp(
          0.0,
          1.0,
        );
      }
      NavalArt.paintBuoy(
        canvas,
        center,
        cell,
        p,
        time: time,
        phase: scatter(i, 3) * 6.28,
        wrong: lost && !isMine,
        pop: pop,
      );
      if (pop > 0 && pop < 1) {
        NavalArt.paintSparkle(
          canvas,
          center - Offset(0, cell * 0.3),
          cell * 0.9,
          p.lamp,
          pop,
        );
      }
    }

    // ---- The ship ----------------------------------------------------------
    var damage = 0.0;
    if (lost) {
      damage = state._blastDelay.isEmpty || blastT >= 1
          ? 1
          : ((blastT - shipBurstStart - 0.03) / 0.1).clamp(0.0, 1.0);
    } else if (state._repair.value < 1) {
      damage = 1 - Curves.easeOutCubic.transform(state._repair.value);
    }
    final ship = shipRect;
    if (state._repair.value < 1) {
      // A glow while the ship is put back together.
      final t = state._repair.value;
      canvas.drawOval(
        ship.inflate(cell * (0.25 + 0.6 * t)),
        Paint()..color = p.sonar.withValues(alpha: 0.22 * (1 - t)),
      );
      canvas.drawOval(
        ship.inflate(cell * (0.1 + 0.3 * t)),
        Paint()..color = p.sonar.withValues(alpha: 0.2 * (1 - t)),
      );
    }
    final sail = allClear <= 0
        ? 0.0
        : Curves.easeInOutCubic.transform(
            ((allClear - 0.12) / 0.88).clamp(0.0, 1.0),
          );
    // (A sea that can be zoomed is drawn fresh, so that she stays sharp.)
    final stamped = state.widget.keepSeaAsPicture;
    final patched = game.extraLivesUsed > 0;
    NavalArt.paintShip(
      canvas,
      ship,
      p,
      time: time,
      damage: damage,
      patched: patched,
      sail: game.isWon ? sail : 0,
      still: stamped && damage <= 0
          ? state._shipStamp(
              p,
              ship.size,
              pixelRatio,
              patched: patched,
              wrecked: false,
            )
          : null,
      wreck: stamped && damage >= 1
          ? state._shipStamp(
              p,
              ship.size,
              pixelRatio,
              patched: false,
              wrecked: true,
            )
          : null,
    );

    // ---- The field going up -------------------------------------------------
    if (blasting && blastT > 0) {
      state._blastDelay.forEach((mine, delay) {
        NavalArt.paintBlast(
          canvas,
          rectOf(mine).center,
          cell,
          p,
          (blastT - delay) / _burstLength,
          seed: mine,
        );
      });
      // Last of all, the ship: three blasts along her length.
      for (final (index, part) in board.ship.indexed) {
        NavalArt.paintBlast(
          canvas,
          rectOf(part).center,
          cell * 1.7,
          p,
          (blastT - shipBurstStart - index * 0.03) / _shipBurstLength,
          seed: 900 + index,
        );
      }
      // The first mine and the ship each light up the whole sea for a
      // moment.
      for (final (start, strength) in [(0.0, 0.3), (shipBurstStart, 0.36)]) {
        final f = (blastT - start) / 0.07;
        if (f > 0 && f < 1) {
          canvas.drawRect(
            Offset.zero & size,
            Paint()..color = p.fireCore.withValues(alpha: strength * (1 - f)),
          );
        }
      }
    }

    // ---- The all-clear ------------------------------------------------------
    if (allClear > 0 && allClear < 1) {
      _paintAllClear(canvas, size, p, shipCenter, allClear);
    }
    canvas.restore();
  }

  /// Slow bands of light, wave crests and the odd glint on clear water.
  void _paintLightOnWater(
    Canvas canvas,
    Size size,
    NavalPalette p,
    double time,
  ) {
    // Wave crests: a few pale lines that roll slowly down the sea.
    final crests = Path();
    const lines = 7;
    final spacing = size.height / lines;
    final roll = (time * 5) % spacing;
    for (var k = -1; k < lines + 1; k++) {
      final baseY = k * spacing + roll;
      final phase = k * 1.7 + time * 0.6;
      crests.moveTo(0, baseY + math.sin(phase) * cell * 0.16);
      const steps = 14;
      for (var s = 1; s <= steps; s++) {
        final x = size.width * s / steps;
        crests.lineTo(
          x,
          baseY +
              math.sin(phase + x / cell * 0.9) * cell * 0.16 +
              math.sin(phase * 0.7 + x / cell * 0.37) * cell * 0.1,
        );
      }
    }
    canvas.drawPath(
      crests,
      Paint()
        ..color = p.foam.withValues(alpha: 0.055)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, cell * 0.05),
    );

    if (time == 0) return;
    // A broad band of light drifting across.
    final travel = size.width + size.height;
    final at = (time * 22) % (travel * 1.6) - travel * 0.3;
    canvas.save();
    canvas.translate(at, 0);
    canvas.transform(Matrix4.skewX(-0.5).storage);
    canvas.drawRect(
      Rect.fromLTWH(-cell * 2.2, 0, cell * 4.4, size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-cell * 2.2, 0),
          Offset(cell * 2.2, 0),
          [
            Colors.transparent,
            p.foam.withValues(alpha: 0.07),
            Colors.transparent,
          ],
          const [0, 0.5, 1],
        ),
    );
    canvas.restore();

    // Glints: light catching the clear water here and there.
    for (var i = 0; i < board.cells; i++) {
      if (!game.revealed[i] || scatter(i, 9) > 0.11) continue;
      final cycle = (time * 0.33 + scatter(i, 10) * 3) % 3;
      if (cycle >= 1) continue;
      final rect = rectOf(i);
      NavalArt.paintSparkle(
        canvas,
        rect.topLeft +
            Offset(
              cell * (0.2 + 0.6 * scatter(i, 11)),
              cell * (0.2 + 0.6 * scatter(i, 12)),
            ),
        cell * 0.36,
        p.foam,
        cycle,
      );
    }
  }

  /// The sonar pulse spreading from the ship, and the ripple where the
  /// player last swept.
  void _paintSonar(Canvas canvas, Size size, NavalPalette p, Offset from) {
    final pulse = state._pulse.value;
    if (pulse > 0 && pulse < 1) {
      final eased = Curves.easeOutCubic.transform(pulse);
      final reach = math.sqrt(
        size.width * size.width + size.height * size.height,
      );
      final radius = eased * reach * 0.62;
      final fade = 1 - pulse;
      // A soft band behind a bright leading edge.
      final band = Paint()..style = PaintingStyle.stroke;
      for (final (lag, width, alpha) in const [
        (0.0, 2.0, 0.55),
        (0.5, 7.0, 0.16),
        (1.2, 12.0, 0.08),
      ]) {
        final r = radius - cell * lag;
        if (r <= 0) continue;
        canvas.drawCircle(
          from,
          r,
          band
            ..color = p.sonar.withValues(alpha: alpha * fade)
            ..strokeWidth = width,
        );
      }
    }
    final ripple = state._ripple.value;
    if (ripple > 0 && ripple < 1) {
      final eased = Curves.easeOutCubic.transform(ripple);
      for (final lag in const [0.0, 0.3]) {
        final local = ((eased - lag) / (1 - lag)).clamp(0.0, 1.0);
        if (local <= 0) continue;
        canvas.drawCircle(
          state._rippleCenter * cell,
          local * cell * 1.5,
          Paint()
            ..color = p.foam.withValues(alpha: 0.5 * (1 - local))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
    }
  }

  /// "Waters cleared": a wide sonar sweep, then signal flares from the
  /// ship as she gets under way.
  void _paintAllClear(
    Canvas canvas,
    Size size,
    NavalPalette p,
    Offset from,
    double t,
  ) {
    final sweep = (t / 0.6).clamp(0.0, 1.0);
    if (sweep < 1) {
      final eased = Curves.easeOutCubic.transform(sweep);
      final reach = (size.width + size.height) * 0.62;
      canvas.drawCircle(
        from,
        eased * reach,
        Paint()..color = p.sonar.withValues(alpha: 0.10 * (1 - sweep)),
      );
      canvas.drawCircle(
        from,
        eased * reach,
        Paint()
          ..color = p.sonar.withValues(alpha: 0.75 * (1 - sweep))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    final colors = [p.sonar, p.pennant, p.buoyRed, p.foam, p.pennant];
    final span = math.min(size.width, size.height) * 0.46;
    for (var k = 0; k < colors.length; k++) {
      // Fanned out ahead of the ship.
      final angle = -math.pi / 2 + (k - 2) * 0.62;
      final target =
          from +
          Offset(math.cos(angle), math.sin(angle)) *
              span *
              (0.75 + 0.3 * scatter(k, 1));
      NavalArt.paintFlare(
        canvas,
        from - Offset(0, cell * 0.4),
        target,
        cell * 1.5,
        colors[k],
        p,
        (t - 0.1 - k * 0.1) / 0.5,
        seed: k,
      );
    }
  }

  @override
  bool shouldRepaint(_LifePainter old) => true;
}
