import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// The four "How to play" cards. Shown on first launch and from Settings.
const List<TutorialPage> sudokuTutorialPages = [
  TutorialPage(
    title: 'Fill the grid',
    body:
        'Every row, every column and every 3×3 box needs the numbers '
        '1 to 9, each exactly once.',
    illustration: _RulesPicture(),
  ),
  TutorialPage(
    title: 'Tap a cell, then a number',
    body:
        'Matching numbers light up to help you scan the board. A number '
        'that repeats in its row, column or box turns red.',
    illustration: _PlacePicture(),
  ),
  TutorialPage(
    title: 'Pencil in your ideas',
    body:
        'Turn on Notes to jot down small maybe-numbers. Auto notes fills '
        'them in for you, and placing a number tidies them up.',
    illustration: _NotesPicture(),
  ),
  TutorialPage(
    title: 'Play your way',
    body:
        'Stuck? Ask for a hint. Solve the daily puzzle day after day and '
        'your streak earns free hints and new color themes. Settings has '
        'sounds, a 3-mistake challenge and larger text.',
    illustration: _ExtrasPicture(),
  ),
];

/// Opens the tutorial on top of the current screen (used by Settings).
Future<void> openTutorial(BuildContext context) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => HowToPlayScreen(
        pages: sudokuTutorialPages,
        doneLabel: 'Got it',
        onDone: () => Navigator.of(context).pop(),
      ),
    ),
  );
}

const double _pictureSize = 190;

/// A small board with one row, one column and one box shaded.
class _RulesPicture extends StatelessWidget {
  const _RulesPicture();

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _pictureSize,
      child: CustomPaint(painter: _RulesPainter(CalmColors.of(context))),
    );
  }
}

class _RulesPainter extends CustomPainter {
  _RulesPainter(this.colors);

  final CalmColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 9;
    final board = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    canvas.save();
    canvas.clipRRect(board);
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.surface);

    // Row 3, column 6 and the box where they meet, as one even shade
    // (drawn on a see-through layer so the overlaps don't add up).
    final solid = Paint()..color = colors.accent;
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.drawRect(Rect.fromLTWH(0, cell * 2, size.width, cell), solid);
    canvas.drawRect(Rect.fromLTWH(cell * 5, 0, cell, size.height), solid);
    canvas.drawRect(Rect.fromLTWH(cell * 3, 0, cell * 3, cell * 3), solid);
    canvas.restore();
    canvas.drawRect(
      Rect.fromLTWH(cell * 5, cell * 2, cell, cell),
      Paint()..color = colors.accent.withValues(alpha: 0.55),
    );

    final thin = Paint()
      ..color = colors.gridLine
      ..strokeWidth = 1;
    final thick = Paint()
      ..color = colors.boxLine
      ..strokeWidth = 1.5;
    for (var k = 1; k < 9; k++) {
      final p = k * cell;
      final paint = k % 3 == 0 ? thick : thin;
      canvas.drawLine(Offset(p, 0), Offset(p, size.height), paint);
      canvas.drawLine(Offset(0, p), Offset(size.width, p), paint);
    }
    canvas.restore();
    canvas.drawRRect(
      board.deflate(0.75),
      Paint()
        ..color = colors.boxLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_RulesPainter old) => old.colors != colors;
}

/// A strip of cells: a selected cell, matching numbers lit, one clash.
class _PlacePicture extends StatelessWidget {
  const _PlacePicture();

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return _Picture(
      child: SizedBox(
        width: 250,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _DemoCell('7', fill: colors.accent.withValues(alpha: 0.20)),
                const _DemoCell('2'),
                _DemoCell(
                  '7',
                  fill: colors.accent.withValues(alpha: 0.34),
                  color: colors.accent,
                ),
                const _DemoCell(''),
                _DemoCell(
                  '2',
                  fill: colors.error.withValues(alpha: 0.24),
                  color: colors.error,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                for (final d in const ['5', '6', '7', '8', '9'])
                  Expanded(
                    child: Text(
                      d,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w300,
                        color: d == '7' ? colors.accent : colors.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The pictures are drawings, so the text-size setting must not stretch
/// the digits inside them out of their boxes.
class _Picture extends StatelessWidget {
  const _Picture({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withNoTextScaling(child: child);
}

class _DemoCell extends StatelessWidget {
  const _DemoCell(this.text, {this.fill, this.color});

  final String text;
  final Color? fill;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Expanded(
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Color.alphaBlend(fill ?? Colors.transparent, colors.surface),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.gridLine),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w500,
              color: color ?? colors.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// One big cell full of pencil marks, next to the Notes button.
class _NotesPicture extends StatelessWidget {
  const _NotesPicture();

  static const _marks = {1, 4, 5, 8};

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return _Picture(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 120,
            height: 120,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.boxLine, width: 1.5),
            ),
            child: Column(
              children: [
                for (var r = 0; r < 3; r++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var c = 0; c < 3; c++)
                          Expanded(
                            child: Center(
                              child: Text(
                                _marks.contains(r * 3 + c + 1)
                                    ? '${r * 3 + c + 1}'
                                    : '',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w500,
                                  color: r * 3 + c + 1 == 5
                                      ? colors.accent
                                      : colors.textMuted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 28),
          const _RoundIcon(Icons.edit_outlined, active: true),
        ],
      ),
    );
  }
}

/// Hint, daily streak and settings icons.
class _ExtrasPicture extends StatelessWidget {
  const _ExtrasPicture();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RoundIcon(Icons.lightbulb_outline_rounded),
        SizedBox(width: 20),
        _RoundIcon(Icons.calendar_month_rounded, active: true),
        SizedBox(width: 20),
        _RoundIcon(Icons.tune_rounded),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon(this.icon, {this.active = false});

  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? colors.accent.withValues(alpha: 0.16) : colors.surface,
      ),
      child: Icon(icon, size: 32, color: active ? colors.accent : colors.text),
    );
  }
}
