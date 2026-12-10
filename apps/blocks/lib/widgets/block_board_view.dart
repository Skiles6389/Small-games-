import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/board.dart';
import '../engine/piece.dart';
import '../game/game_controller.dart';
import '../theme/neon_arcade.dart';
import 'block_colors.dart';
import 'jelly_brick.dart';
import 'piece_view.dart';

/// How far above the finger the dragged piece is drawn, so the hand does
/// not hide it.
const dragLift = 96.0;

/// One jelly droplet flying out of a cleared cell.
class ClearSplat {
  const ClearSplat({
    required this.row,
    required this.col,
    required this.colorIndex,
    required this.angle,
    required this.distance,
    required this.size,
    required this.delay,
  });

  final int row;
  final int col;
  final int colorIndex;
  final double angle;
  final double distance;
  final double size;
  final double delay;
}

/// The 8×8 board plus the tray of three pieces, with drag-to-place and
/// juicy jelly motion (squish, land wobble, clear splat).
class BlockBoardView extends StatefulWidget {
  const BlockBoardView({
    super.key,
    required this.controller,
    required this.playable,
    this.clearingCells = const {},
    this.clearingColors = const {},
    this.landingCells = const {},
    this.clearProgress = 0,
    this.onClearAnimationDone,
  });

  final GameController controller;
  final bool playable;

  /// Cells currently playing a clear flash (board indexes).
  final Set<int> clearingCells;

  /// Color index per clearing cell (for splat droplets).
  final Map<int, int> clearingColors;

  /// Cells that just landed and should wobble.
  final Set<int> landingCells;

  /// 0 → 1 progress of the current clear animation.
  final double clearProgress;
  final VoidCallback? onClearAnimationDone;

  @override
  State<BlockBoardView> createState() => _BlockBoardViewState();
}

class _BlockBoardViewState extends State<BlockBoardView>
    with SingleTickerProviderStateMixin {
  final _boardKey = GlobalKey();
  final _stackKey = GlobalKey();
  int? _dragTrayIndex;
  Offset? _dragFingerLocal;
  Offset? _lastFingerGlobal;
  Offset _dragVelocity = Offset.zero;
  (int row, int col)? _ghostOrigin;
  bool _ghostValid = false;

  late final AnimationController _breath;

  GameController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    // Keep idle jelly breath off in tests (and Reduce Motion) so
    // pumpAndSettle / screenshots can finish.
    if (AmbientMotion.enabled) {
      _breath.repeat();
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  Offset? _toStackLocal(Offset global) {
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.globalToLocal(global);
  }

  void _startDrag(int trayIndex, Offset global) {
    if (!widget.playable) return;
    setState(() {
      _dragTrayIndex = trayIndex;
      _dragFingerLocal = _toStackLocal(global);
      _lastFingerGlobal = global;
      _dragVelocity = Offset.zero;
      _ghostOrigin = null;
      _ghostValid = false;
    });
  }

  void _updateDrag(Offset global) {
    if (_dragTrayIndex == null) return;
    final piece = _c.game.tray[_dragTrayIndex!];
    if (piece == null) return;
    final fingerLocal = _toStackLocal(global);
    final prev = _lastFingerGlobal;
    var velocity = _dragVelocity;
    if (prev != null) {
      final delta = global - prev;
      // Light exponential smooth so squish doesn't jitter.
      velocity = Offset(
        velocity.dx * 0.55 + delta.dx * 0.45,
        velocity.dy * 0.55 + delta.dy * 0.45,
      );
    }
    _lastFingerGlobal = global;

    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      setState(() {
        _dragFingerLocal = fingerLocal;
        _dragVelocity = velocity;
      });
      return;
    }

    final cell = box.size.width / BlockBoard.size;
    final aim = global.translate(0, -dragLift);
    final local = box.globalToLocal(aim);
    final originCol =
        ((local.dx / cell) - piece.width / 2).round().clamp(
          0,
          BlockBoard.size - piece.width,
        );
    final originRow =
        ((local.dy / cell) - piece.height / 2).round().clamp(
          0,
          BlockBoard.size - piece.height,
        );
    final valid = _c.game.board.canPlace(piece, originRow, originCol);
    setState(() {
      _dragFingerLocal = fingerLocal;
      _dragVelocity = velocity;
      _ghostOrigin = (originRow, originCol);
      _ghostValid = valid;
    });
  }

  void _endDrag() {
    final trayIndex = _dragTrayIndex;
    final origin = _ghostOrigin;
    final valid = _ghostValid;
    setState(() {
      _dragTrayIndex = null;
      _dragFingerLocal = null;
      _lastFingerGlobal = null;
      _dragVelocity = Offset.zero;
      _ghostOrigin = null;
      _ghostValid = false;
    });
    if (trayIndex == null || origin == null || !valid) {
      if (trayIndex != null) {
        GameServices.of(context).feedback.play(FeedbackEvent.error);
      }
      return;
    }
    _c.place(trayIndex, origin.$1, origin.$2);
  }

  void _cancelDrag() {
    setState(() {
      _dragTrayIndex = null;
      _dragFingerLocal = null;
      _lastFingerGlobal = null;
      _dragVelocity = Offset.zero;
      _ghostOrigin = null;
      _ghostValid = false;
    });
  }

  List<ClearSplat> _buildSplats() {
    if (widget.clearingCells.isEmpty) return const [];
    final rng = math.Random(widget.clearingCells.hashCode);
    final splats = <ClearSplat>[];
    for (final index in widget.clearingCells) {
      final row = index ~/ BlockBoard.size;
      final col = index % BlockBoard.size;
      final color = widget.clearingColors[index] ?? 0;
      final n = 3 + rng.nextInt(3);
      for (var i = 0; i < n; i++) {
        splats.add(
          ClearSplat(
            row: row,
            col: col,
            colorIndex: color,
            angle: rng.nextDouble() * math.pi * 2,
            distance: 18 + rng.nextDouble() * 36,
            size: 5 + rng.nextDouble() * 7,
            delay: rng.nextDouble() * 0.18,
          ),
        );
      }
    }
    return splats;
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final palette = BlockPalette.ofTheme(colors);
    final game = _c.game;
    final splats = _buildSplats();

    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSide =
            constraints.maxWidth.clamp(0.0, constraints.maxHeight * 0.72);
        final cell = boardSide / BlockBoard.size;
        final trayCell = (boardSide / 12).clamp(18.0, 28.0);

        return Stack(
          key: _stackKey,
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                _BoardGrid(
                  key: _boardKey,
                  side: boardSide,
                  board: game.board,
                  palette: palette,
                  colors: colors,
                  breath: _breath,
                  clearingCells: widget.clearingCells,
                  clearingColors: widget.clearingColors,
                  landingCells: widget.landingCells,
                  clearProgress: widget.clearProgress,
                  splats: splats,
                  ghost: _ghostOrigin == null ||
                          _dragTrayIndex == null ||
                          game.tray[_dragTrayIndex!] == null
                      ? null
                      : (
                          piece: game.tray[_dragTrayIndex!]!,
                          row: _ghostOrigin!.$1,
                          col: _ghostOrigin!.$2,
                          valid: _ghostValid,
                        ),
                ),
                const SizedBox(height: 18),
                _TrayRow(
                  tray: game.tray,
                  palette: palette,
                  cellSize: trayCell,
                  hiddenIndex: _dragTrayIndex,
                  enabled: widget.playable,
                  breath: _breath,
                  onDragStart: _startDrag,
                  onDragUpdate: _updateDrag,
                  onDragEnd: _endDrag,
                  onDragCancel: _cancelDrag,
                ),
              ],
            ),
            if (_dragTrayIndex != null &&
                _dragFingerLocal != null &&
                game.tray[_dragTrayIndex!] != null)
              _FloatingPiece(
                localFinger: _dragFingerLocal!,
                piece: game.tray[_dragTrayIndex!]!,
                cellSize: cell * 0.92,
                palette: palette,
                velocity: _dragVelocity,
              ),
          ],
        );
      },
    );
  }
}

class _BoardGrid extends StatelessWidget {
  const _BoardGrid({
    super.key,
    required this.side,
    required this.board,
    required this.palette,
    required this.colors,
    required this.breath,
    required this.clearingCells,
    required this.clearingColors,
    required this.landingCells,
    required this.clearProgress,
    required this.splats,
    required this.ghost,
  });

  final double side;
  final BlockBoard board;
  final BlockPalette palette;
  final CalmColors colors;
  final Animation<double> breath;
  final Set<int> clearingCells;
  final Map<int, int> clearingColors;
  final Set<int> landingCells;
  final double clearProgress;
  final List<ClearSplat> splats;
  final ({BlockPiece piece, int row, int col, bool valid})? ghost;

  @override
  Widget build(BuildContext context) {
    final cell = side / BlockBoard.size;
    final gap = cell * 0.07;
    final brick = cell - gap;

    final ghostCells = <int>{};
    if (ghost != null) {
      for (final c in ghost!.piece.placedAt(ghost!.row, ghost!.col)) {
        ghostCells.add(board.index(c.row, c.col));
      }
    }

    return Container(
      width: side,
      height: side,
      padding: EdgeInsets.all(gap / 2),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: NeonArcade.hotPink, width: 2),
        boxShadow: [
          BoxShadow(
            color: NeonArcade.hotPink.withValues(alpha: 0.45),
            blurRadius: 18,
            spreadRadius: 0.5,
          ),
          BoxShadow(
            color: NeonArcade.violet.withValues(alpha: 0.28),
            blurRadius: 32,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var r = 0; r < BlockBoard.size; r++)
            for (var c = 0; c < BlockBoard.size; c++)
              Positioned(
                left: c * cell + gap / 2,
                top: r * cell + gap / 2,
                width: brick,
                height: brick,
                child: _Cell(
                  index: board.index(r, c),
                  value: board.at(r, c),
                  palette: palette,
                  emptyColor: colors.surfaceHigh.withValues(alpha: 0.55),
                  breath: breath,
                  clearing: clearingCells.contains(board.index(r, c)),
                  clearingColor: clearingColors[board.index(r, c)],
                  clearProgress: clearProgress,
                  landing: landingCells.contains(board.index(r, c)),
                  ghost: ghostCells.contains(board.index(r, c)),
                  ghostValid: ghost?.valid ?? false,
                  ghostColor: ghost == null
                      ? null
                      : palette.of(ghost!.piece.colorIndex),
                ),
              ),
          if (splats.isNotEmpty && clearProgress > 0)
            ...splats.map((s) {
              final t = ((clearProgress - s.delay) / (1 - s.delay))
                  .clamp(0.0, 1.0);
              if (t <= 0) return const SizedBox.shrink();
              final ease = Curves.easeOutCubic.transform(t);
              final fade = (1 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
              final dx = math.cos(s.angle) * s.distance * ease;
              final dy = math.sin(s.angle) * s.distance * ease +
                  10 * ease * ease;
              final left = s.col * cell + cell / 2 + dx - s.size / 2;
              final top = s.row * cell + cell / 2 + dy - s.size / 2;
              return Positioned(
                left: left,
                top: top,
                child: Transform.scale(
                  scale: (1.15 - 0.55 * ease).clamp(0.2, 1.2),
                  child: JellyDroplet(
                    color: palette.of(s.colorIndex),
                    size: s.size,
                    opacity: fade,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.index,
    required this.value,
    required this.palette,
    required this.emptyColor,
    required this.breath,
    required this.clearing,
    required this.clearingColor,
    required this.clearProgress,
    required this.landing,
    required this.ghost,
    required this.ghostValid,
    required this.ghostColor,
  });

  final int index;
  final int value;
  final BlockPalette palette;
  final Color emptyColor;
  final Animation<double> breath;
  final bool clearing;
  final int? clearingColor;
  final double clearProgress;
  final bool landing;
  final bool ghost;
  final bool ghostValid;
  final Color? ghostColor;

  @override
  Widget build(BuildContext context) {
    if (clearing) {
      return _ClearingJelly(
        color: palette.of(clearingColor ?? 0),
        progress: clearProgress,
      );
    }

    if (value != BlockBoard.empty) {
      return _FilledJelly(
        index: index,
        color: palette.of(value),
        breath: breath,
        landing: landing,
      );
    }

    if (ghost && ghostColor != null) {
      return JellyBrick(
        color: ghostValid ? ghostColor! : const Color(0xFFE8918C),
        opacity: ghostValid ? 0.42 : 0.35,
        depth: 0.25,
        showHighlight: false,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: emptyColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: NeonArcade.violet.withValues(alpha: 0.55),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: NeonArcade.hotPink.withValues(alpha: 0.12),
            blurRadius: 4,
          ),
        ],
      ),
    );
  }
}

class _FilledJelly extends StatelessWidget {
  const _FilledJelly({
    required this.index,
    required this.color,
    required this.breath,
    required this.landing,
  });

  final int index;
  final Color color;
  final Animation<double> breath;
  final bool landing;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: breath,
      builder: (context, child) {
        final phase = (breath.value * math.pi * 2) + index * 0.55;
        final breathScale = 1 + math.sin(phase) * 0.018;
        final breathSkew = math.sin(phase * 0.85) * 0.012;

        Widget jelly = child!;
        if (landing) {
          jelly = _LandWobble(child: jelly);
        }

        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(0, 0, breathScale)
            ..setEntry(1, 1, 2 - breathScale)
            ..setEntry(0, 1, breathSkew),
          child: jelly,
        );
      },
      child: JellyBrick(color: color),
    );
  }
}

/// Quick scale + skew spring when a block lands.
class _LandWobble extends StatefulWidget {
  const _LandWobble({required this.child});

  final Widget child;

  @override
  State<_LandWobble> createState() => _LandWobbleState();
}

class _LandWobbleState extends State<_LandWobble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _squash;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
    _squash = CurvedAnimation(parent: _c, curve: Curves.elasticOut);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _squash,
      builder: (context, child) {
        // elasticOut goes past 1 — use that overshoot as jelly wobble.
        final t = _squash.value;
        final scaleX = 1.18 - 0.18 * t.clamp(0.0, 1.2);
        final scaleY = 0.78 + 0.22 * t.clamp(0.0, 1.2);
        final skew = (1 - t.clamp(0.0, 1.0)) * 0.14 * math.sin(t * math.pi * 3);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(0, 0, scaleX)
            ..setEntry(1, 1, scaleY)
            ..setEntry(0, 1, skew),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _ClearingJelly extends StatelessWidget {
  const _ClearingJelly({required this.color, required this.progress});

  final Color color;
  final double progress;

  @override
  Widget build(BuildContext context) {
    // Neon flash: white/magenta burst, then squash out.
    final t = progress.clamp(0.0, 1.0);
    double scaleX = 1;
    double scaleY = 1;
    double opacity = 1;
    var flash = 0.0;
    if (t < 0.28) {
      final u = t / 0.28;
      flash = Curves.easeOut.transform(u);
      scaleX = 1 + 0.45 * flash;
      scaleY = 1 + 0.45 * flash;
    } else if (t < 0.65) {
      final u = (t - 0.28) / 0.37;
      flash = 1 - 0.4 * u;
      scaleX = 1.45 - 0.55 * Curves.easeOutBack.transform(u);
      scaleY = 1.45 - 0.7 * Curves.easeOut.transform(u);
      opacity = 1 - 0.2 * u;
    } else {
      final u = (t - 0.65) / 0.35;
      flash = 0.4 * (1 - u);
      scaleX = 0.9 + 0.5 * u;
      scaleY = 0.75 - 0.55 * u;
      opacity = (1 - Curves.easeIn.transform(u)).clamp(0.0, 1.0);
    }
    final neon = Color.lerp(
      color,
      NeonArcade.hotPink,
      0.35 + 0.45 * flash,
    )!;
    final lit = Color.lerp(neon, Colors.white, 0.55 * flash)!;
    return Stack(
      alignment: Alignment.center,
      children: [
        if (flash > 0.05)
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: NeonArcade.hotPink.withValues(alpha: 0.7 * flash),
                  blurRadius: 18 * flash,
                  spreadRadius: 4 * flash,
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.45 * flash),
                  blurRadius: 10 * flash,
                ),
              ],
            ),
          ),
        Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(
            scaleX.clamp(0.05, 2.4),
            scaleY.clamp(0.05, 2.4),
            1,
          ),
          child: JellyBrick(
            color: lit,
            opacity: opacity,
            depth: 1.35,
          ),
        ),
      ],
    );
  }
}

class _TrayRow extends StatelessWidget {
  const _TrayRow({
    required this.tray,
    required this.palette,
    required this.cellSize,
    required this.hiddenIndex,
    required this.enabled,
    required this.breath,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final List<BlockPiece?> tray;
  final BlockPalette palette;
  final double cellSize;
  final int? hiddenIndex;
  final bool enabled;
  final Animation<double> breath;
  final void Function(int index, Offset global) onDragStart;
  final void Function(Offset global) onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onDragCancel;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Row(
      children: [
        for (var i = 0; i < tray.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _TraySlot(
              piece: tray[i],
              palette: palette,
              cellSize: cellSize,
              hidden: hiddenIndex == i,
              enabled: enabled && tray[i] != null,
              colors: colors,
              breath: breath,
              slotIndex: i,
              onDragStart: (g) => onDragStart(i, g),
              onDragUpdate: onDragUpdate,
              onDragEnd: onDragEnd,
              onDragCancel: onDragCancel,
            ),
          ),
        ],
      ],
    );
  }
}

class _TraySlot extends StatelessWidget {
  const _TraySlot({
    required this.piece,
    required this.palette,
    required this.cellSize,
    required this.hidden,
    required this.enabled,
    required this.colors,
    required this.breath,
    required this.slotIndex,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final BlockPiece? piece;
  final BlockPalette palette;
  final double cellSize;
  final bool hidden;
  final bool enabled;
  final CalmColors colors;
  final Animation<double> breath;
  final int slotIndex;
  final void Function(Offset global) onDragStart;
  final void Function(Offset global) onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onDragCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: cellSize * 5.2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: NeonArcade.electricBlue.withValues(alpha: 0.75),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: NeonArcade.electricBlue.withValues(alpha: 0.28),
            blurRadius: 12,
          ),
          BoxShadow(
            color: NeonArcade.violet.withValues(alpha: 0.16),
            blurRadius: 20,
          ),
        ],
      ),
      child: piece == null || hidden
          ? const SizedBox.shrink()
          : Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: enabled ? (e) => onDragStart(e.position) : null,
              onPointerMove: enabled ? (e) => onDragUpdate(e.position) : null,
              onPointerUp: enabled ? (_) => onDragEnd() : null,
              onPointerCancel: enabled ? (_) => onDragCancel() : null,
              child: AnimatedBuilder(
                animation: breath,
                builder: (context, child) {
                  final phase =
                      (breath.value * math.pi * 2) + slotIndex * 1.1;
                  final scale = 1 + math.sin(phase) * 0.03;
                  return Transform.scale(
                    scale: scale,
                    child: Opacity(
                      opacity: enabled ? 1 : 0.45,
                      child: child,
                    ),
                  );
                },
                child: PieceView(
                  piece: piece!,
                  cellSize: cellSize,
                  palette: palette,
                  depth: 1.15,
                ),
              ),
            ),
    );
  }
}

class _FloatingPiece extends StatelessWidget {
  const _FloatingPiece({
    required this.localFinger,
    required this.piece,
    required this.cellSize,
    required this.palette,
    required this.velocity,
  });

  final Offset localFinger;
  final BlockPiece piece;
  final double cellSize;
  final BlockPalette palette;
  final Offset velocity;

  @override
  Widget build(BuildContext context) {
    final width = piece.width * cellSize;
    final height = piece.height * cellSize;
    final speed = velocity.distance.clamp(0.0, 40.0);
    final stretch = (speed / 40.0) * 0.22;
    final dirX = speed == 0 ? 0.0 : velocity.dx / (speed + 0.001);
    final dirY = speed == 0 ? 0.0 : velocity.dy / (speed + 0.001);
    // Squish against motion, stretch along it.
    final scaleX = 1 - stretch * 0.35 + stretch * dirX.abs() * 0.55;
    final scaleY = 1 - stretch * 0.35 + stretch * dirY.abs() * 0.55;
    final skew = dirX * stretch * 0.35;

    return Positioned(
      left: localFinger.dx - width / 2,
      top: localFinger.dy - dragLift - height / 2,
      child: IgnorePointer(
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(0, 0, scaleX.clamp(0.75, 1.35) * 1.06)
            ..setEntry(1, 1, scaleY.clamp(0.75, 1.35) * 1.06)
            ..setEntry(0, 1, skew),
          child: PieceView(
            piece: piece,
            cellSize: cellSize,
            palette: palette,
            opacity: 0.98,
            depth: 1.25,
          ),
        ),
      ),
    );
  }
}
