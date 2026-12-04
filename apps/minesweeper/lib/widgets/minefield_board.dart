import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/mine_board.dart';
import '../game/game_controller.dart';
import '../game/mine_game.dart';
import 'naval_art.dart';
import 'sea_window.dart';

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
///
/// A sea too big for one picture (Expert, Admiral, or any sea zoomed far
/// in: see [longestPicture]) is drawn the same way, but its picture is
/// cut into squares of [chunkCells] cells a side, and only the squares in
/// view are made. A square is made again when the water in it changes,
/// or when the view settles at a zoom it is too coarse for. A sea of a
/// thousand tiles then costs no more than the part of it on screen, and
/// a sweep redraws one square of it.
class MinefieldBoard extends StatefulWidget {
  const MinefieldBoard({
    super.key,
    required this.controller,
    required this.cellSize,
    this.onBlastDone,
    this.onAllClearDone,
    this.window,
    this.onTooSmallToTap,
  });

  final GameController controller;
  final double cellSize;

  /// How the sea is being looked at, if it can be zoomed and moved
  /// around. Null for a sea that just sits there, whole.
  final SeaWindow? window;

  /// Called (with the place, measured from the board's top left corner)
  /// when a finger taps a sea that is zoomed out so far that its cells
  /// are too small to hit: smaller than [minTapCell] on screen. The tap
  /// does not sweep; the view is expected to zoom in there instead.
  final void Function(Offset at)? onTooSmallToTap;

  /// The smallest a cell may be on screen for a finger to sweep it or
  /// drop a buoy on it. (A sea of two hundred mines is no place for a
  /// tap that lands one cell off.)
  static const minTapCell = 22.0;

  /// The same for a mouse, which can point at much less.
  static const minClickCell = 10.0;

  /// The most explosions drawn in full at one time. A big sea has two
  /// hundred mines; the ones past this count (the last to go off) are
  /// drawn from ready-made pictures, all of them in a single call.
  static const fullBlasts = 48;

  /// A buoy on a cell smaller than this on screen is drawn from a
  /// ready-made picture and holds still: when a big sea is zoomed out
  /// there can be two hundred of them in view.
  static const liveBuoyCell = 20.0;

  /// The side, in cells, of the squares the picture of a sea that is
  /// moved around is cut into.
  static const chunkCells = 6;

  /// The most pixels along one side of a picture. (Every phone's graphics
  /// chip can hold a picture this size; not every one a bigger one.)
  static const longestPicture = 2048;

  /// The most pixels the squares in view may have between them. (Past
  /// that they are made a little less sharp.)
  static const pictureBudget = 5.0e6;

  /// The most pixels of new pictures made in one frame, once the first
  /// is made. When a whole screen of squares is wanted at once (the view
  /// has just settled at a new zoom), they are made a few a frame; a
  /// square whose turn has not come is drawn straight to the screen
  /// meanwhile, so nothing is ever missing or out of date.
  static const pixelsAFrame = 1.0e6;

  /// Counts the pictures of the sea (or of a square of it) that have been
  /// made (for tests).
  @visibleForTesting
  static int seaPictures = 0;

  /// Called when the chain of explosions has played out.
  final VoidCallback? onBlastDone;

  /// Called when the all-clear after a win has played out.
  final VoidCallback? onAllClearDone;

  /// How long a finger must rest on a cell to drop a buoy. Shorter than
  /// the usual long press, so marking mines keeps pace with sweeping.
  static const longPressDuration = Duration(milliseconds: 250);

  /// The same on a sea that is dragged about: a little longer, so that a
  /// finger that rests for a moment before it drags does not leave a
  /// buoy behind.
  static const longPressDurationMoving = Duration(milliseconds: 350);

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

  /// The ready-made pictures of the sea, square by square (see
  /// [_paintSeaPictures]). A small sea is one square.
  final Map<int, _SeaPicture> _seaPictures = {};
  final ValueNotifier<int> _seaVersion = ValueNotifier(0);

  /// How the sea was last drawn: colors and sizes.
  int _seaLook = 0;

  /// Something on the sea may have changed: look at it again.
  void _seaNeedsDrawing() => _seaVersion.value++;

  void _dropSeaPictures() {
    for (final picture in _seaPictures.values) {
      picture.image.dispose();
    }
    _seaPictures.clear();
  }

  /// How much sharper than life size the ready-made pictures (mines,
  /// buoys, the ship) are: the zoom the view last came to rest at, in
  /// steps, so that a small change of zoom does not make them all again.
  double _stampZoom = 1;

  double _stampZoomNow() {
    final window = widget.window;
    if (window == null) return 1;
    if (!window.zooming.value) {
      const step = 1.25;
      // (Rounded up: never coarser than the zoom calls for.)
      final steps = (math.log(window.zoom) / math.log(step) - 0.05).ceil();
      _stampZoom = math.pow(step, steps.clamp(-6, 3)).toDouble();
    }
    return _stampZoom;
  }

  /// Mines drawn once and stamped wherever one is needed (there can be
  /// two hundred on screen while the field goes up).
  final Map<bool, ui.Image> _mineStamps = {};
  double _mineStampSize = 0;
  int _mineStampPalette = 0;

  /// A buoy at rest, for a sea that is zoomed far out.
  ui.Image? _buoyStamp;
  double _buoyStampSize = 0;
  int _buoyStampPalette = 0;

  /// Fire, a shock ring, smoke and a drop of spray, side by side in one
  /// picture, for the explosions that are not drawn in full.
  ui.Image? _blastSheet;
  int _blastSheetPalette = 0;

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
    // While water is opening, the cells that are opening are drawn live
    // on top of the picture (see [_SeaPainter._paintOpening]); only when
    // they are all clear is the picture made again, with them in it.
    _reveal
      ..addListener(() => _seaVersion.value++)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _seaNeedsDrawing();
      });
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
    widget.window?.onSecondFinger = null;
    _dropSeaPictures();
    _seaVersion.dispose();
    _dropMineStamps();
    _buoyStamp?.dispose();
    _blastSheet?.dispose();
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

  /// A buoy at rest as a ready-made picture, [extent] logical pixels
  /// square (the buoy stands in the middle of it).
  ui.Image _buoyStampFor(NavalPalette p, double extent, double pixelRatio) {
    final paletteId = Object.hash(p.buoyRed, p.buoyWhite, p.pennant, p.foam);
    final old = _buoyStamp;
    if (old != null &&
        _buoyStampSize == extent * pixelRatio &&
        _buoyStampPalette == paletteId) {
      return old;
    }
    old?.dispose();
    _buoyStampSize = extent * pixelRatio;
    _buoyStampPalette = paletteId;
    final recorder = ui.PictureRecorder();
    NavalArt.paintBuoy(
      Canvas(recorder)..scale(pixelRatio),
      Offset(extent / 2, extent / 2),
      extent,
      p,
    );
    final picture = recorder.endRecording();
    final pixels = (extent * pixelRatio).ceil();
    final image = picture.toImageSync(pixels, pixels);
    picture.dispose();
    return _buoyStamp = image;
  }

  /// See [_blastSheet]. Each of the four pictures is [BlastSheet.tile]
  /// pixels square.
  ui.Image _blastSheetFor(NavalPalette p) {
    final paletteId = Object.hash(p.fireOuter, p.fireMid, p.fireCore, p.smoke);
    final old = _blastSheet;
    if (old != null && _blastSheetPalette == paletteId) return old;
    old?.dispose();
    _blastSheetPalette = paletteId;
    final recorder = ui.PictureRecorder();
    NavalArt.paintBlastSheet(Canvas(recorder), p);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      BlastSheet.tile * BlastSheet.count,
      BlastSheet.tile,
    );
    picture.dispose();
    return _blastSheet = image;
  }

  /// Shows the sea in [seen] (measured from the board's top left corner)
  /// from its ready-made pictures, making the ones that are missing or
  /// out of date.
  ///
  /// The sea is cut into squares of [MinefieldBoard.chunkCells] cells a
  /// side (a sea whose whole picture is no longer than
  /// [MinefieldBoard.longestPicture] pixels is a single square). A square
  /// is drawn into a picture the first time it comes into view, and
  /// again only when the water in it (or touching it) changes, or when
  /// the view comes to rest at a zoom the picture is too coarse, or far
  /// too fine, for. Squares that are well out of view are let go.
  void _paintSeaPictures(
    Canvas canvas,
    _SeaPainter painter,
    Size size,
    Rect seen,
  ) {
    final window = widget.window;
    final board = _board;
    final cell = widget.cellSize;
    final all = Offset.zero & size;
    final wanted = painter.pixelRatio * (window?.zoom ?? 1);
    final resting = !(window?.zooming.value ?? false);
    // (One square for the whole sea, unless that would be a picture too
    // long for some phones to hold.)
    final whole =
        math.max(size.width, size.height) * wanted <=
        MinefieldBoard.longestPicture;
    final span = whole
        ? math.max(board.columns, board.rows)
        : MinefieldBoard.chunkCells;
    final side = span * cell;
    final firstColumn = (seen.left / side).floor();
    final lastColumn = ((seen.right - 0.01) / side).floor();
    final firstRow = (seen.top / side).floor();
    final lastRow = ((seen.bottom - 0.01) / side).floor();
    // No sharper than the budget allows for this many squares.
    final inView = (lastColumn - firstColumn + 1) * (lastRow - firstRow + 1);
    final squarePixels =
        math.min(side + 2, size.width) * math.min(side + 2, size.height);
    final detail = math.min(
      wanted,
      math.sqrt(MinefieldBoard.pictureBudget / (inView * squarePixels)),
    );
    final clear = painter.clearNow();
    final frame = _c.flagMode && !_game.isOver;
    final paint = Paint();
    var madeNow = 0.0;
    var waiting = false;

    for (var row = firstRow; row <= lastRow; row++) {
      for (var column = firstColumn; column <= lastColumn; column++) {
        final key = row * 4096 + column;
        // What the square shows: the water in it and one cell round it
        // (the foam along a square's edge depends on its neighbours).
        final water = <int>[frame ? 1 : 0];
        var word = 0;
        var bits = 0;
        for (var r = row * span - 1; r <= (row + 1) * span; r++) {
          if (r < 0 || r >= board.rows) continue;
          for (var c = column * span - 1; c <= (column + 1) * span; c++) {
            if (c < 0 || c >= board.columns) continue;
            word = word * 2 + (clear[r * board.columns + c] ? 1 : 0);
            if (++bits == 30) {
              water.add(word);
              word = 0;
              bits = 0;
            }
          }
        }
        water.add(word);

        var picture = _seaPictures[key];
        final stale =
            picture == null ||
            !picture.shows(water) ||
            (resting &&
                (wanted > picture.madeFor * 1.12 ||
                    wanted < picture.madeFor * 0.55));
        if (stale) {
          // (A sliver more than the square, so that no seam shows where
          // two squares meet.)
          final region = Rect.fromLTWH(
            column * side,
            row * side,
            side,
            side,
          ).inflate(1).intersect(all);
          final width = (region.width * detail).ceil();
          final height = (region.height * detail).ceil();
          if (madeNow > 0 &&
              madeNow + width * height > MinefieldBoard.pixelsAFrame) {
            // Enough new pictures for one frame. This square waits its
            // turn; if what it has is out of date (or it has nothing), it
            // is drawn straight to the screen for now.
            waiting = true;
            if (picture == null || !picture.shows(water)) {
              canvas.save();
              painter._paintSea(canvas, size, region, clear);
              canvas.restore();
              continue;
            }
          } else {
            madeNow += width * height;
            final recorder = ui.PictureRecorder();
            final onto = Canvas(recorder)
              ..scale(detail)
              ..translate(-region.left, -region.top);
            painter._paintSea(onto, size, region, clear);
            final recorded = recorder.endRecording();
            picture?.image.dispose();
            picture = _SeaPicture(
              image: recorded.toImageSync(width, height),
              region: Rect.fromLTWH(
                region.left,
                region.top,
                width / detail,
                height / detail,
              ),
              water: water,
              madeFor: wanted,
            );
            recorded.dispose();
            _seaPictures[key] = picture;
            MinefieldBoard.seaPictures++;
          }
        }
        canvas.drawImageRect(
          picture.image,
          Rect.fromLTWH(
            0,
            0,
            picture.image.width.toDouble(),
            picture.image.height.toDouble(),
          ),
          picture.region,
          paint
            // (Shown much smaller than it was made, it would glitter.)
            ..filterQuality = wanted < picture.madeFor * 0.8
                ? FilterQuality.medium
                : FilterQuality.low,
        );
      }
    }

    if (waiting) {
      // The rest next frame.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _seaNeedsDrawing();
      });
    }

    // Squares more than one out of view are let go.
    _seaPictures.removeWhere((key, picture) {
      final row = key ~/ 4096;
      final column = key % 4096;
      final near =
          row >= firstRow - 1 &&
          row <= lastRow + 1 &&
          column >= firstColumn - 1 &&
          column <= lastColumn + 1;
      if (!near) picture.image.dispose();
      return !near;
    });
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
    // (Only the squares of the sea whose water changed are drawn again.)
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

  /// True if the sea is zoomed out so far that its cells are too small
  /// on screen to be hit with [kind] (a finger, a mouse).
  bool _tooSmallToTap(PointerDeviceKind? kind) {
    final window = widget.window;
    if (window == null) return false;
    final least = kind == PointerDeviceKind.mouse
        ? MinefieldBoard.minClickCell
        : MinefieldBoard.minTapCell;
    return widget.cellSize * window.zoom < least - 0.01;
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
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    // Colors or sizes may have changed: draw the sea afresh.
    final look = Object.hash(
      palette.sonar,
      palette.deepWater,
      palette.shallowWater,
      widget.cellSize,
      larger,
      pixelRatio,
      _board,
    );
    if (look != _seaLook) {
      _seaLook = look;
      _dropSeaPictures();
    }
    final window = widget.window;
    final board = RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (recognizer) => recognizer
                ..onTapUp = (details) {
                  // The fingers of a pinch never sweep.
                  if (window != null && window.severalFingers) return;
                  final cell = _cellAt(details.localPosition);
                  if (cell == null) return;
                  if (_tooSmallToTap(details.kind)) {
                    widget.onTooSmallToTap?.call(details.localPosition);
                    return;
                  }
                  _c.tap(cell);
                }
                // With a mouse, the right button drops a buoy.
                ..onSecondaryTapUp = (details) {
                  final cell = _cellAt(details.localPosition);
                  if (cell != null && !_tooSmallToTap(details.kind)) {
                    _c.longPress(cell);
                  }
                },
            ),
        _HoldRecognizer: GestureRecognizerFactoryWithHandlers<_HoldRecognizer>(
          () => _HoldRecognizer(
            duration: window != null && window.roams
                ? MinefieldBoard.longPressDurationMoving
                : MinefieldBoard.longPressDuration,
          ),
          (recognizer) {
            // A second finger makes it a pinch: the first one stops
            // waiting to become a long press, and the pinch can win.
            window?.onSecondFinger = recognizer.giveUp;
            recognizer.onLongPressStart = (details) {
              if (window != null &&
                  (window.severalFingers || _tooSmallToTap(window.lastKind))) {
                return;
              }
              final cell = _cellAt(details.localPosition);
              if (cell != null) _c.longPress(cell);
            };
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
          // (A sea that is moved around is drawn again as it moves: the
          // picture may have to follow.)
          repaint: Listenable.merge([
            _seaVersion,
            if (window != null) ...[window.transform, window.zooming],
          ]),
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
            if (window != null) ...[window.transform, window.zooming],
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

/// A long press that can be called off (see [SeaWindow.onSecondFinger]).
class _HoldRecognizer extends LongPressGestureRecognizer {
  _HoldRecognizer({super.duration});

  void giveUp() => resolve(GestureDisposition.rejected);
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

  /// The part of the board in view (all of it, unless it is a sea that
  /// is moved around), and how much the view enlarges it.
  Rect seenOf(Size size) {
    final all = Offset.zero & size;
    final window = state.widget.window;
    return window == null ? all : window.boardInView.intersect(all);
  }

  double get zoom => state.widget.window?.zoom ?? 1;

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

/// A ready-made picture of the sea, or of one square of it.
class _SeaPicture {
  const _SeaPicture({
    required this.image,
    required this.region,
    required this.water,
    required this.madeFor,
  });

  final ui.Image image;

  /// Where on the board the picture goes.
  final Rect region;

  /// What it shows: which of its cells are clear water (thirty to a
  /// number), and before those whether the frame is buoy-colored.
  final List<int> water;

  /// The pixels per logical pixel the view called for when it was made.
  final double madeFor;

  bool shows(List<int> other) {
    if (other.length != water.length) return false;
    for (var i = 0; i < water.length; i++) {
      if (other[i] != water[i]) return false;
    }
    return true;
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
    final seen = seenOf(size);
    if (seen.width <= 0 || seen.height <= 0) return;
    // Draw the sea into a picture once, then show that picture until the
    // game changes. (Hundreds of tiles and glowing numbers are far more
    // work than one picture, and the layer above repaints many times a
    // second.)
    state._paintSeaPictures(canvas, this, size, seen);
    _paintOpening(canvas, size, seen);
  }

  /// Which cells are clear water in the pictures of the sea. (Water that
  /// is opening right now stays deep in them; it is drawn on top, frame
  /// by frame, until it is clear: see [_paintOpening].)
  List<bool> clearNow() {
    final opening = state._reveal.value < 1
        ? state._revealDistance
        : const <int, double>{};
    return [
      for (var i = 0; i < board.cells; i++)
        game.revealed[i] && !opening.containsKey(i),
    ];
  }

  /// Draws the [part] of the sea that is wanted (measured from the
  /// board's top left corner), with clear water where [clearWater] says.
  void _paintSea(Canvas canvas, Size size, Rect part, List<bool> clearWater) {
    final p = palette;
    final outline = outlineOf(size);
    // Nothing is drawn beyond the part that is wanted. (The rounded
    // corners and the frame only matter to a part at the edge.)
    final atEdge =
        part.left <= 2 ||
        part.top <= 2 ||
        part.right >= size.width - 2 ||
        part.bottom >= size.height - 2;
    canvas.save();
    canvas.clipRect(part);
    if (atEdge) canvas.clipRRect(outline);
    canvas.drawRect(part, Paint()..color = p.abyss);

    // The cells in (or touching) the part to draw.
    final firstColumn = (part.left / cell).floor().clamp(0, board.columns - 1);
    final lastColumn = (part.right / cell).ceil().clamp(0, board.columns - 1);
    final firstRow = (part.top / cell).floor().clamp(0, board.rows - 1);
    final lastRow = (part.bottom / cell).ceil().clamp(0, board.rows - 1);
    final cells = [
      for (var row = firstRow; row <= lastRow; row++)
        for (var column = firstColumn; column <= lastColumn; column++)
          row * board.columns + column,
    ];

    final tileRadius = Radius.circular(cell * 0.16);
    final clear = [for (final open in clearWater) open ? 1.0 : 0.0];

    // ---- Deep water: one tile per cell, darker further down ------------
    final deep = Paint();
    final marks = Path();
    for (final i in cells) {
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
    for (final i in cells) {
      if (clear[i] <= 0) continue;
      canvas.drawRect(
        rectOf(i).inflate(0.3),
        Paint()..color = p.shallowWater.withValues(alpha: clear[i]),
      );
    }

    // The sea is lit around the ship and darker towards the edges.
    final shipCenter = state._shipCenter * cell;
    canvas.drawRect(part, _seaLight(size));

    // Faint range rings around the ship.
    final ring = Paint()
      ..color = p.sonar.withValues(alpha: 0.075)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final farthest = (size.width + size.height) / 2;
    // (Only the rings that pass through this part.)
    final nearest = Offset(
      shipCenter.dx.clamp(part.left, part.right),
      shipCenter.dy.clamp(part.top, part.bottom),
    );
    final reach = [
      part.topLeft,
      part.topRight,
      part.bottomLeft,
      part.bottomRight,
    ].map((corner) => (corner - shipCenter).distance).reduce(math.max);
    final from = (nearest - shipCenter).distance;
    for (var r = cell * 2.5; r < farthest; r += cell * 2.5) {
      if (r < from - 1 || r > reach + 1) continue;
      canvas.drawCircle(shipCenter, r, ring);
    }

    // Thin lines between cells of clear water, and a pale edge of foam
    // where clear water meets deep water.
    final line = Paint()
      ..color = p.line.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final shore = Path();
    for (final i in cells) {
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
    final shipCells = board.ship.toSet();
    for (final i in cells) {
      if (clear[i] < 1 || shipCells.contains(i)) continue;
      _paintNumber(canvas, i, 1);
    }

    // The frame turns buoy-colored in buoy mode, so the mode is hard to
    // miss.
    if (atEdge) {
      canvas.drawRRect(
        outline.deflate(1),
        Paint()
          ..color = state._c.flagMode && !game.isOver ? p.buoyRed : p.frame
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    canvas.restore();
  }

  /// The light on the sea: bright around the ship, darker towards the
  /// edges.
  Paint _seaLight(Size size) => Paint()
    ..shader = ui.Gradient.radial(
      state._shipCenter * cell,
      math.max(size.width, size.height) * 0.72,
      [
        palette.shallowLight.withValues(alpha: NavalPalette.seaLight),
        Colors.transparent,
        Colors.black.withValues(alpha: NavalPalette.seaShade),
      ],
      const [0, 0.45, 1],
    );

  /// The sonar number of cell [i] (nothing, if no mine touches it), as
  /// far faded in as [shown] says.
  void _paintNumber(Canvas canvas, int i, double shown) {
    final number = game.numberAt(i);
    if (number == 0) return;
    final painter = state._digit(
      number,
      cell * (larger ? 0.66 : 0.56),
      palette.number(number),
    );
    final rect = rectOf(i);
    if (shown < 1) {
      canvas.saveLayer(
        rect,
        Paint()..color = Colors.white.withValues(alpha: shown),
      );
    }
    painter.paint(
      canvas,
      rect.center - Offset(painter.width / 2, painter.height / 2),
    );
    if (shown < 1) canvas.restore();
  }

  /// The water that is opening right now, on top of the picture: each
  /// cell turns from deep to clear as the front reaches it. (A handful
  /// of cells a frame, not the whole picture again.)
  void _paintOpening(Canvas canvas, Size size, Rect seen) {
    if (state._reveal.value >= 1) return;
    final shown = <int, double>{};
    for (final i in state._revealDistance.keys) {
      if (!game.revealed[i] || !seen.overlaps(rectOf(i))) continue;
      final clear = clearness(i);
      if (clear > 0) shown[i] = clear;
    }
    if (shown.isEmpty) return;
    canvas.save();
    canvas.clipRRect(outlineOf(size));
    final lit = Path();
    shown.forEach((i, clear) {
      final rect = rectOf(i).inflate(0.3);
      canvas.drawRect(
        rect,
        Paint()..color = palette.shallowWater.withValues(alpha: clear),
      );
      lit.addRect(rect);
    });
    canvas.save();
    canvas.clipPath(lit);
    canvas.drawRect(Offset.zero & size, _seaLight(size));
    canvas.restore();
    final line = Paint()
      ..color = palette.line.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final shipCells = board.ship.toSet();
    shown.forEach((i, clear) {
      if (clear >= 1) canvas.drawRect(rectOf(i), line);
      if (clear > 0.35 && !shipCells.contains(i)) {
        _paintNumber(canvas, i, clear);
      }
    });
    canvas.restore();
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

    // Only what is in view is drawn (with room for what reaches over
    // the edge of its cell).
    final seen = seenOf(size).inflate(cell * 1.5);
    final onScreen = cell * zoom;
    final detail = pixelRatio * state._stampZoomNow();

    _paintLightOnWater(canvas, size, p, time, seen);
    _paintSonar(canvas, size, p, shipCenter);

    // ---- Buoys and mines ---------------------------------------------------
    final allClearReach = (board.rows + board.columns) * 0.5;
    // A sea zoomed far out can have two hundred buoys in view: they are
    // then drawn from one ready-made picture, and hold still.
    final liveBuoys = onScreen >= MinefieldBoard.liveBuoyCell;
    final mines = <Rect>[];
    final hotMines = <Rect>[];
    final stillBuoys = <RSTransform>[];
    for (var i = 0; i < board.cells; i++) {
      final isMine = board.mines[i];
      final flagged = game.flagged[i];
      if (!isMine && !flagged) continue;
      if (game.revealed[i]) continue;
      final center = rectOf(i).center;
      if (!seen.contains(center)) continue;
      if (lost && isMine) {
        // Mines show once the chain of explosions reaches them (or at
        // once, if the game was already lost when it was opened).
        final delay = state._blastDelay[i];
        final shown = delay == null || blastT >= 1 || blastT >= delay + 0.03;
        if (shown) {
          (game.exploded.contains(i) ? hotMines : mines).add(rectOf(i));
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
      final wrong = lost && !isMine;
      if (liveBuoys || wrong) {
        NavalArt.paintBuoy(
          canvas,
          center,
          cell,
          p,
          time: time,
          phase: scatter(i, 3) * 6.28,
          wrong: wrong,
          pop: pop,
        );
      } else {
        // The same jump as a live buoy makes, about where it floats.
        final jump = math.sin(pop * math.pi);
        final scale = 1 + 0.3 * jump;
        final foot = center + Offset(0, cell * 0.27);
        stillBuoys.add(
          RSTransform(
            scale / detail,
            0,
            foot.dx - scale * cell / 2,
            foot.dy - scale * cell * (0.77 + 0.12 * jump),
          ),
        );
      }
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
    if (stillBuoys.isNotEmpty) {
      final stamp = state._buoyStampFor(p, cell, detail);
      final source = Rect.fromLTWH(
        0,
        0,
        stamp.width.toDouble(),
        stamp.height.toDouble(),
      );
      canvas.drawAtlas(
        stamp,
        stillBuoys,
        List.filled(stillBuoys.length, source),
        null,
        null,
        null,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    // All the mines of a kind in one call.
    for (final (hot, places) in [(false, mines), (true, hotMines)]) {
      if (places.isEmpty) continue;
      final stamp = state._mineStamp(p, cell, detail, hot: hot);
      final source = Rect.fromLTWH(
        0,
        0,
        stamp.width.toDouble(),
        stamp.height.toDouble(),
      );
      canvas.drawAtlas(
        stamp,
        [
          for (final place in places)
            RSTransform(cell / stamp.width, 0, place.left, place.top),
        ],
        List.filled(places.length, source),
        null,
        null,
        null,
        Paint()..filterQuality = FilterQuality.medium,
      );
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
    final patched = game.extraLivesUsed > 0;
    NavalArt.paintShip(
      canvas,
      ship,
      p,
      time: time,
      damage: damage,
      patched: patched,
      sail: game.isWon ? sail : 0,
      still: damage <= 0
          ? state._shipStamp(
              p,
              ship.size,
              detail,
              patched: patched,
              wrecked: false,
            )
          : null,
      wreck: damage >= 1
          ? state._shipStamp(
              p,
              ship.size,
              detail,
              patched: false,
              wrecked: true,
            )
          : null,
    );

    // ---- The field going up -------------------------------------------------
    if (blasting && blastT > 0) {
      // The explosions going on in view right now, first to go off first.
      final reach = seenOf(size).inflate(cell * 2.6);
      final going = <(int, double)>[];
      state._blastDelay.forEach((mine, delay) {
        final t = (blastT - delay) / _burstLength;
        if (t > 0 && t < 1 && reach.contains(rectOf(mine).center)) {
          going.add((mine, t));
        }
      });
      // Up to a point each one is drawn in full: smoke, rings, fire,
      // spray and debris. Past that (a big sea zoomed out has two hundred
      // of them going at once, each too small to make out), they are
      // drawn from ready-made pictures, all in one call.
      final full = onScreen < MinefieldBoard.liveBuoyCell
          ? 0
          : math.min(going.length, MinefieldBoard.fullBlasts);
      if (going.length > full) {
        going.sort((a, b) => b.$2.compareTo(a.$2));
        NavalArt.paintBlasts(canvas, state._blastSheetFor(p), [
          for (final (mine, t) in going.skip(full))
            (rectOf(mine).center, t, mine),
        ], cell);
      }
      for (final (mine, t) in going.take(full)) {
        NavalArt.paintBlast(
          canvas,
          rectOf(mine).center,
          cell,
          p,
          t,
          seed: mine,
        );
      }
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
    Rect seen,
  ) {
    // Wave crests: a few pale lines that roll slowly down the sea (seven
    // on the smaller boards, more on a taller sea).
    final crests = Path();
    final lines = math.max(7, (board.rows / 2.4).round());
    final spacing = size.height / lines;
    final roll = (time * 5) % spacing;
    final steps = math.max(14, board.columns);
    for (var k = -1; k < lines + 1; k++) {
      final baseY = k * spacing + roll;
      if (baseY < seen.top - cell || baseY > seen.bottom + cell) continue;
      final phase = k * 1.7 + time * 0.6;
      crests.moveTo(0, baseY + math.sin(phase) * cell * 0.16);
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
      if (!seen.overlaps(rect)) continue;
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
