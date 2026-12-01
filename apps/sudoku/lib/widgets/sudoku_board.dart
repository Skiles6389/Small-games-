import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/sudoku_solver.dart';
import '../game/game_controller.dart';
import '../game/sudoku_settings.dart';

enum _Shade { none, related, sameNumber, selected }

/// The 9x9 grid. Rebuilds whenever the [controller] changes.
class SudokuBoard extends StatelessWidget {
  const SudokuBoard({
    super.key,
    required this.controller,
    this.onCellTap,
    this.wave,
  });

  final GameController controller;
  final ValueChanged<int>? onCellTap;

  /// While this runs from 0 to 1, a soft ripple spreads over the cells from
  /// the last move (the win celebration).
  final Animation<double>? wave;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final game = controller.game;
    final settings = controller.settings;
    final selected = controller.selected;
    final selectedDigit = selected == null ? 0 : game.values[selected];
    final showMistakes = controller.mistakesVisible;
    final conflicts = settings.highlightConflicts
        ? game.conflicts()
        : const <int>{};
    final larger = CalmTextScale.isLarger(context);
    final waveOrigin = controller.lastMoveCell ?? 40;

    _Shade shadeFor(int i) {
      if (selected == null) return _Shade.none;
      if (i == selected) return _Shade.selected;
      if (settings.highlightSameNumbers &&
          selectedDigit != 0 &&
          game.values[i] == selectedDigit) {
        return _Shade.sameNumber;
      }
      if (settings.highlightRelated &&
          (SudokuSolver.rowOf(i) == SudokuSolver.rowOf(selected) ||
              SudokuSolver.colOf(i) == SudokuSolver.colOf(selected) ||
              SudokuSolver.boxOf(i) == SudokuSolver.boxOf(selected))) {
        return _Shade.related;
      }
      return _Shade.none;
    }

    // Digits are sized from the cell, so the phone's text scaling must not
    // stretch them past it. "Larger text" picks bigger sizes instead.
    return MediaQuery.withNoTextScaling(
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cellSize = constraints.maxWidth / 9;
            return ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: colors.surface,
                child: Stack(
                  children: [
                    Column(
                      children: [
                        for (var r = 0; r < 9; r++)
                          Expanded(
                            child: Row(
                              children: [
                                for (var c = 0; c < 9; c++)
                                  Expanded(
                                    child: _Cell(
                                      key: ValueKey('cell-${r * 9 + c}'),
                                      index: r * 9 + c,
                                      value: game.values[r * 9 + c],
                                      notes: game.notes[r * 9 + c],
                                      isGiven: game.isGiven(r * 9 + c),
                                      isRevealed: game.isRevealed(r * 9 + c),
                                      isWrong:
                                          showMistakes &&
                                          game.isWrong(r * 9 + c),
                                      isConflict: conflicts.contains(r * 9 + c),
                                      shade: shadeFor(r * 9 + c),
                                      noteHighlight:
                                          settings.highlightSameNumbers
                                          ? selectedDigit
                                          : 0,
                                      cellSize: cellSize,
                                      larger: larger,
                                      wave: wave,
                                      waveDistance: _distance(
                                        r * 9 + c,
                                        waveOrigin,
                                      ),
                                      onTap: onCellTap,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(painter: _GridPainter(colors)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static double _distance(int a, int b) {
    final dr = SudokuSolver.rowOf(a) - SudokuSolver.rowOf(b);
    final dc = SudokuSolver.colOf(a) - SudokuSolver.colOf(b);
    return math.sqrt(dr * dr + dc * dc);
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.index,
    required this.value,
    required this.notes,
    required this.isGiven,
    required this.isRevealed,
    required this.isWrong,
    required this.isConflict,
    required this.shade,
    required this.noteHighlight,
    required this.cellSize,
    required this.larger,
    required this.wave,
    required this.waveDistance,
    required this.onTap,
  });

  final int index;
  final int value;
  final int notes;
  final bool isGiven;
  final bool isRevealed;
  final bool isWrong;
  final bool isConflict;
  final _Shade shade;
  final int noteHighlight;
  final double cellSize;
  final bool larger;
  final Animation<double>? wave;
  final double waveDistance;
  final ValueChanged<int>? onTap;

  /// Farthest two cells can be apart (corner to corner).
  static const _maxDistance = 11.4;

  /// How strongly this cell glows at wave progress [t]: each cell waits for
  /// the ripple to reach it, then rises and falls once.
  double _pulse(double t) {
    final start = waveDistance / _maxDistance * 0.62;
    final local = ((t - start) / 0.38).clamp(0.0, 1.0);
    return math.sin(local * math.pi);
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);

    var background = switch (shade) {
      _Shade.selected => colors.accent.withValues(alpha: 0.34),
      _Shade.sameNumber => colors.accent.withValues(alpha: 0.20),
      _Shade.related => Colors.white.withValues(alpha: 0.05),
      _Shade.none => Colors.transparent,
    };
    if (isConflict) {
      background = Color.alphaBlend(
        colors.error.withValues(alpha: 0.24),
        background,
      );
    } else if (isWrong) {
      background = Color.alphaBlend(
        colors.error.withValues(alpha: 0.12),
        background,
      );
    }

    final Color digitColor;
    if (isGiven) {
      digitColor = colors.text;
    } else if (isWrong || isConflict) {
      digitColor = colors.error;
    } else if (isRevealed) {
      digitColor = colors.text.withValues(alpha: 0.75);
    } else {
      digitColor = colors.accent;
    }

    final FontWeight digitWeight;
    if (shade == _Shade.sameNumber || isConflict) {
      digitWeight = FontWeight.w600;
    } else {
      digitWeight = isGiven ? FontWeight.w500 : FontWeight.w400;
    }

    Widget content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: Tween(begin: 0.6, end: 1.0).animate(animation),
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: value != 0
          ? Text(
              '$value',
              key: ValueKey('v$value'),
              style: TextStyle(
                fontSize: cellSize * (larger ? 0.66 : 0.56),
                height: 1,
                fontWeight: digitWeight,
                color: digitColor,
              ),
            )
          : notes != 0
          ? _Notes(
              key: const ValueKey('notes'),
              notes: notes,
              highlight: noteHighlight,
              cellSize: cellSize,
              larger: larger,
            )
          : const SizedBox.shrink(key: ValueKey('empty')),
    );

    final cell = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null ? null : () => onTap!(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: background,
          // An outline sets the selected cell apart from the cells that
          // merely hold the same number.
          border: shade == _Shade.selected
              ? Border.all(color: colors.accent, width: 2)
              : null,
        ),
        alignment: Alignment.center,
        child: content,
      ),
    );

    final wave = this.wave;
    if (wave == null) return cell;
    return AnimatedBuilder(
      animation: wave,
      builder: (context, child) {
        final pulse = _pulse(wave.value);
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: 0.45 * pulse),
          ),
          child: Transform.scale(scale: 1 - 0.10 * pulse, child: child),
        );
      },
      child: cell,
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({
    super.key,
    required this.notes,
    required this.highlight,
    required this.cellSize,
    required this.larger,
  });

  final int notes;
  final int highlight;
  final double cellSize;
  final bool larger;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final style = TextStyle(
      fontSize: cellSize * (larger ? 0.29 : 0.24),
      height: 1,
      fontWeight: FontWeight.w500,
    );
    return Padding(
      padding: EdgeInsets.all(cellSize * (larger ? 0.03 : 0.06)),
      child: Column(
        children: [
          for (var r = 0; r < 3; r++)
            Expanded(
              child: Row(
                children: [
                  for (var c = 0; c < 3; c++)
                    Expanded(
                      child: Center(
                        child: Builder(
                          builder: (context) {
                            final d = r * 3 + c + 1;
                            if (notes & (1 << d) == 0) {
                              return const SizedBox.shrink();
                            }
                            final lit = d == highlight;
                            return Text(
                              '$d',
                              style: style.copyWith(
                                color: lit ? colors.accent : colors.textMuted,
                                fontWeight: lit ? FontWeight.w800 : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.colors);

  final CalmColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final thin = Paint()
      ..color = colors.gridLine
      ..strokeWidth = 1;
    final thick = Paint()
      ..color = colors.boxLine
      ..strokeWidth = 2;
    final step = size.width / 9;
    for (var k = 1; k < 9; k++) {
      final p = k * step;
      final paint = k % 3 == 0 ? thick : thin;
      canvas.drawLine(Offset(p, 0), Offset(p, size.height), paint);
      canvas.drawLine(Offset(0, p), Offset(size.width, p), paint);
    }
    final border = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(14),
    ).deflate(1);
    canvas.drawRRect(
      border,
      Paint()
        ..color = colors.boxLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => oldDelegate.colors != colors;
}
