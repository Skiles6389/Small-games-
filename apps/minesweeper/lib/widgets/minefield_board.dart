import 'dart:math' as math;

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
/// opening outwards, a sonar ping, the chain of explosions, the repair
/// and the all-clear.
class MinefieldBoard extends StatefulWidget {
  const MinefieldBoard({
    super.key,
    required this.controller,
    required this.cellSize,
    this.onBlastDone,
    this.onAllClearDone,
  });

  final GameController controller;
  final double cellSize;

  /// Called when the chain of explosions has played out.
  final VoidCallback? onBlastDone;

  /// Called when the all-clear sweep after a win has played out.
  final VoidCallback? onAllClearDone;

  /// How long a finger must rest on a cell to drop a buoy. Shorter than
  /// the usual long press, so marking mines keeps pace with sweeping.
  static const longPressDuration = Duration(milliseconds: 250);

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
  late final AnimationController _ping = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
    value: 1,
  );
  late final AnimationController _blast = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2700),
  );
  late final AnimationController _repair = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late final AnimationController _allClear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// How far (in cells) each cell of the water that is opening right now
  /// is from where it started.
  Map<int, double> _revealDistance = const {};
  double _revealReach = 1;

  /// Where the current sonar ping started (in cells) and how far it goes.
  Offset _pingCenter = Offset.zero;
  double _pingReach = 3;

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
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // People who asked their phone for less motion get no animations.
    _still = MediaQuery.disableAnimationsOf(context);
    if (!_opened) {
      _opened = true;
      // A fresh board: the clear water spreads out from the ship.
      if (!_still && !_game.isOver && _game.elapsedSeconds == 0) {
        _spread(_board.opening, from: null);
        _startPing(_shipCenter, reach: _board.rows * 0.75);
      }
    }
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
    _reveal.dispose();
    _ping.dispose();
    _blast.dispose();
    _repair.dispose();
    _allClear.dispose();
    for (final painter in _digits.values) {
      painter.dispose();
    }
    super.dispose();
  }

  /// The middle of the ship, in cells.
  Offset get _shipCenter {
    final middle = _board.ship[_board.ship.length ~/ 2];
    return Offset(_board.columnOf(middle) + 0.5, _board.rowOf(middle) + 0.5);
  }

  Offset _cellMiddle(int i) =>
      Offset(_board.columnOf(i) + 0.5, _board.rowOf(i) + 0.5);

  void _onGameChanged() {
    final event = _c.lastEvent;
    if (event != null && event.serial != _seenSerial) {
      _seenSerial = event.serial;
      _play(event);
    }
    // Now and then the ship pings its sonar, while a game is being played.
    final seconds = _game.elapsedSeconds;
    if (seconds != _seenSeconds) {
      _seenSeconds = seconds;
      if (!_still &&
          !_c.isPaused &&
          !_game.isOver &&
          seconds % 9 == 0 &&
          !_ping.isAnimating) {
        _startPing(_shipCenter, reach: 5);
      }
    }
  }

  void _play(BoardEvent event) {
    switch (event.kind) {
      case BoardEventKind.opened:
        if (_still) return;
        _spread(event.cells, from: event.origin);
        if (event.origin != null) {
          _startPing(_cellMiddle(event.origin!), reach: 2.6);
        }
      case BoardEventKind.exploded:
        _startBlast(event.origin ?? _game.exploded.first);
      case BoardEventKind.repaired:
        _blast.value = 0;
        _blastDelay = const {};
        if (_still) return;
        _repair.forward(from: 0);
        _startPing(_shipCenter, reach: 4);
      case BoardEventKind.won:
        if (_still) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onAllClearDone?.call();
          });
          return;
        }
        _allClear.forward(from: 0).whenComplete(() {
          if (mounted) widget.onAllClearDone?.call();
        });
      case BoardEventKind.restarted:
        _blast.value = 0;
        _blastDelay = const {};
        _allClear.value = 0;
        _repair.value = 1;
        if (_still) return;
        _spread(_board.opening, from: null);
        _startPing(_shipCenter, reach: _board.rows * 0.75);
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

  void _startPing(Offset center, {required double reach}) {
    _pingCenter = center;
    _pingReach = reach;
    _ping.forward(from: 0);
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
        mine: _BoardPainter.chainLength * distances[mine]! / farthest,
    };
    if (_still) {
      _blast.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onBlastDone?.call();
      });
      return;
    }
    _blast.forward(from: 0).whenComplete(() {
      if (mounted) widget.onBlastDone?.call();
    });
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
          // A soft glow, like a reading on a sonar screen.
          shadows: [
            Shadow(color: color.withValues(alpha: 0.55), blurRadius: 6),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  /// The shake while the field goes up: strong at first, then settling.
  Offset get _shake {
    final t = _blast.value / _BoardPainter.shakeEnd;
    if (_still || !_blast.isAnimating || t <= 0 || t >= 1) return Offset.zero;
    // A second jolt when the ship itself goes.
    final jolt = t > 0.6 ? 1.0 : 0.75;
    final strength = 7 * jolt * math.pow(1 - t, 1.2).toDouble();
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
      child: CustomPaint(
        size: size,
        painter: _BoardPainter(
          state: this,
          palette: palette,
          cell: widget.cellSize,
          larger: larger,
          repaint: Listenable.merge([
            _c,
            _reveal,
            _ping,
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

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.state,
    required this.palette,
    required this.cell,
    required this.larger,
    required Listenable repaint,
  }) : super(repaint: repaint);

  /// The explosion animation in three parts: the chain of mines (this
  /// share of it), then the ship going down, then a moment to take in the
  /// wreck before the game-over panel covers it.
  static const chainLength = 0.40;
  static const _burstLength = 0.19;
  static const _shipBurstStart = 0.47;
  static const _shipBurstLength = 0.22;

  /// When the shaking has died away.
  static const shakeEnd = 0.74;

  final _MinefieldBoardState state;
  final NavalPalette palette;
  final double cell;
  final bool larger;

  MineGame get game => state._game;
  MineBoard get board => state._board;

  Rect _rect(int i) => Rect.fromLTWH(
    board.columnOf(i) * cell,
    board.rowOf(i) * cell,
    cell,
    cell,
  );

  Rect get _shipRect {
    final first = _rect(board.ship.first);
    final last = _rect(board.ship.last);
    return Rect.fromLTRB(first.left, first.top, last.right, last.bottom);
  }

  /// How clear cell [i] looks right now (0 = still deep, 1 = clear), while
  /// newly opened water is spreading.
  double _clearness(int i) {
    final t = state._reveal.value;
    if (t >= 1) return 1;
    final distance = state._revealDistance[i];
    if (distance == null) return 1;
    final front = t * (state._revealReach + 2.5);
    return ((front - distance) / 2.5).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final outline = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(math.min(14, cell * 0.4)),
    );
    canvas.save();
    canvas.clipRRect(outline);
    canvas.drawRect(Offset.zero & size, Paint()..color = p.abyss);

    final blastT = state._blast.value;
    final lost = game.isLost;
    final shipCells = board.ship.toSet();
    final tileRadius = Radius.circular(cell * 0.16);
    final deep = Paint()..color = p.deepWater;

    // ---- Water ------------------------------------------------------------
    for (var i = 0; i < board.cells; i++) {
      final rect = _rect(i);
      final clear = game.revealed[i] ? _clearness(i) : 0.0;
      if (clear < 1) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(0.9), tileRadius),
          deep,
        );
      }
      if (clear > 0) {
        canvas.drawRect(
          rect.inflate(0.3),
          Paint()..color = p.shallowWater.withValues(alpha: clear),
        );
      }
    }

    // Faint sonar rings around the ship.
    final shipCenter = state._shipCenter * cell;
    final ring = Paint()
      ..color = p.sonar.withValues(alpha: 0.075)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final farthest = (size.width + size.height) / 2;
    for (var r = cell * 2.5; r < farthest; r += cell * 2.5) {
      canvas.drawCircle(shipCenter, r, ring);
    }
    // Thin lines between cells of clear water (deep water is already in
    // separate tiles).
    final line = Paint()
      ..color = p.line.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < board.cells; i++) {
      if (game.revealed[i] && _clearness(i) >= 1) {
        canvas.drawRect(_rect(i), line);
      }
    }

    // ---- Numbers, buoys and mines -----------------------------------------
    final fontSize = cell * (larger ? 0.66 : 0.56);
    final allClear = state._allClear.value;
    for (var i = 0; i < board.cells; i++) {
      if (shipCells.contains(i)) continue;
      final rect = _rect(i);
      final center = rect.center;
      if (game.revealed[i]) {
        final number = game.numberAt(i);
        final clear = _clearness(i);
        if (number > 0 && clear > 0.35) {
          final painter = state._digit(number, fontSize, p.number(number));
          if (clear < 1) {
            canvas.saveLayer(
              rect,
              Paint()..color = Colors.white.withValues(alpha: clear),
            );
          }
          painter.paint(
            canvas,
            center - Offset(painter.width / 2, painter.height / 2),
          );
          if (clear < 1) canvas.restore();
        }
        continue;
      }

      final isMine = board.mines[i];
      if (lost && isMine) {
        // Mines show once the chain of explosions reaches them (or at
        // once, if the game was already lost when it was opened).
        final delay = state._blastDelay[i];
        final shown = delay == null || blastT >= 1 || blastT >= delay + 0.04;
        if (shown) {
          NavalArt.paintMine(
            canvas,
            center,
            cell * 0.26,
            p,
            hot: game.exploded.contains(i),
          );
        } else if (game.flagged[i]) {
          NavalArt.paintBuoy(canvas, center, cell, p);
        }
        continue;
      }
      if (game.flagged[i]) {
        // On the all-clear, each buoy bobs as the sweep passes it.
        var scale = 1.0;
        if (allClear > 0 && allClear < 1) {
          final d = (state._cellMiddle(i) - state._shipCenter).distance;
          final reach = (board.rows + board.columns) * 0.5;
          final local = ((allClear * (reach + 2) - d) / 2).clamp(0.0, 1.0);
          scale = 1 + 0.35 * math.sin(local * math.pi);
        }
        NavalArt.paintBuoy(
          canvas,
          center,
          cell,
          p,
          wrong: lost && !isMine,
          scale: scale,
        );
      }
    }

    // ---- The ship ----------------------------------------------------------
    var damage = 0.0;
    if (lost) {
      damage = state._blastDelay.isEmpty || blastT >= 1
          ? 1
          : ((blastT - _shipBurstStart - 0.04) / 0.14).clamp(0.0, 1.0);
    } else if (state._repair.value < 1) {
      damage = 1 - Curves.easeOutCubic.transform(state._repair.value);
    }
    final shipRect = _shipRect;
    if (state._repair.value < 1) {
      // A glow while the ship is put back together.
      final t = state._repair.value;
      canvas.drawOval(
        shipRect.inflate(cell * (0.2 + 0.5 * t)),
        Paint()
          ..color = p.sonar.withValues(alpha: 0.28 * (1 - t))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.3),
      );
    }
    NavalArt.paintShip(canvas, shipRect, p, damage: damage);

    // ---- Things in motion --------------------------------------------------
    final pingT = state._ping.value;
    if (pingT > 0 && pingT < 1) {
      final eased = Curves.easeOutCubic.transform(pingT);
      for (final lag in const [0.0, 0.22]) {
        final local = ((eased - lag) / (1 - lag)).clamp(0.0, 1.0);
        if (local <= 0) continue;
        canvas.drawCircle(
          state._pingCenter * cell,
          local * state._pingReach * cell,
          Paint()
            ..color = p.sonar.withValues(alpha: 0.5 * (1 - local))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
    }

    if (allClear > 0 && allClear < 1) {
      final eased = Curves.easeOutCubic.transform(allClear);
      final reach = (size.width + size.height) * 0.62;
      canvas.drawCircle(
        shipCenter,
        eased * reach,
        Paint()
          ..color = p.sonar.withValues(alpha: 0.75 * (1 - allClear))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      canvas.drawCircle(
        shipCenter,
        eased * reach,
        Paint()..color = p.sonar.withValues(alpha: 0.10 * (1 - allClear)),
      );
    }

    if (lost && state._blastDelay.isNotEmpty && blastT > 0 && blastT < 1) {
      state._blastDelay.forEach((mine, delay) {
        NavalArt.paintBlast(
          canvas,
          _rect(mine).center,
          cell,
          p,
          (blastT - delay) / _burstLength,
        );
      });
      // Last of all, the ship.
      for (final (index, part) in board.ship.indexed) {
        NavalArt.paintBlast(
          canvas,
          _rect(part).center,
          cell * 1.5,
          p,
          (blastT - _shipBurstStart - index * 0.025) / _shipBurstLength,
        );
      }
      // The flash of the first mine lights the whole sea for a moment.
      if (blastT < 0.08) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..color = Colors.white.withValues(
              alpha: 0.22 * (1 - blastT / 0.08),
            ),
        );
      }
    }

    canvas.restore();
    // The frame turns buoy-colored in buoy mode, so the mode is hard to
    // miss.
    canvas.drawRRect(
      outline.deflate(1),
      Paint()
        ..color = state._c.flagMode && !game.isOver ? p.buoy : p.frame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;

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
        rect: _shipRect,
        properties: SemanticsProperties(
          label: game.isLost ? 'Your ship, lost' : 'Your ship',
          textDirection: TextDirection.ltr,
        ),
      ),
      for (var i = 0; i < board.cells; i++)
        if (!ship.contains(i))
          CustomPainterSemantics(
            rect: _rect(i),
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
  bool shouldRebuildSemantics(_BoardPainter old) => true;
}
