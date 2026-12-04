import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'minefield_view.dart';
import 'naval_art.dart';

/// Lettering in the style of a stencil: heavy capitals with a thin break
/// through the middle of every letter, the way markings are sprayed on a
/// hull.
///
/// The break is a hairline in the color of whatever is behind the text
/// ([cutColor], by default the page background), which is far cheaper to
/// draw than cutting the letters themselves.
class StencilText extends StatelessWidget {
  const StencilText(
    this.text, {
    super.key,
    this.size = 16,
    this.color,
    this.cutColor,
    this.letterSpacing,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final double size;
  final Color? color;

  /// The color behind the text.
  final Color? cutColor;
  final double? letterSpacing;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final label = Text(
      text.toUpperCase(),
      textAlign: textAlign,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontSize: size,
        height: 1.1,
        fontWeight: FontWeight.w800,
        letterSpacing: letterSpacing ?? size * 0.14,
        color: color ?? colors.text,
      ),
    );
    // Very small lettering stays whole: the break would only blur it.
    if (size < 15) return label;
    return Stack(
      children: [
        label,
        Positioned.fill(
          child: IgnorePointer(
            child: Align(
              alignment: const Alignment(0, 0.01),
              child: FractionallySizedBox(
                widthFactor: 1,
                heightFactor: 0.066,
                child: ColoredBox(color: cutColor ?? colors.background),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A panel that looks like a plate of the hull: steel that is a little
/// lighter at the top, a bright edge, and a rivet in each corner.
class HullPlate extends StatelessWidget {
  const HullPlate({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.radius = 10,
    this.rivets = true,
    this.lit = false,
    this.pressed = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool rivets;

  /// True draws the edge in the sonar color (something that is switched
  /// on).
  final bool lit;

  /// True draws it pushed in.
  final bool pressed;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: HullPlatePainter(
        NavalPalette.of(CalmColors.of(context)),
        radius: radius,
        rivets: rivets,
        lit: lit,
        pressed: pressed,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class HullPlatePainter extends CustomPainter {
  HullPlatePainter(
    this.palette, {
    this.radius = 10,
    this.rivets = true,
    this.lit = false,
    this.pressed = false,
    this.squareTop = false,
  });

  final NavalPalette palette;
  final double radius;
  final bool rivets;
  final bool lit;
  final bool pressed;

  /// True for a bar across the top of the screen: no rounded top corners
  /// and only a bottom edge.
  final bool squareTop;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final rect = Offset.zero & size;
    final shape = squareTop
        ? RRect.fromRectAndCorners(rect)
        : RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: pressed
              ? [p.plateDark, p.plate]
              : [p.plateLight, p.plate, p.plateDark],
        ).createShader(rect),
    );
    if (squareTop) {
      // A seam along the bottom, lit from above.
      canvas.drawLine(
        rect.bottomLeft - const Offset(0, 1.5),
        rect.bottomRight - const Offset(0, 1.5),
        Paint()
          ..color = p.frame.withValues(alpha: 0.9)
          ..strokeWidth = 1,
      );
      canvas.drawLine(
        rect.bottomLeft - const Offset(0, 0.5),
        rect.bottomRight - const Offset(0, 0.5),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      );
    } else {
      canvas.drawRRect(
        shape.deflate(0.75),
        Paint()
          ..color = lit ? p.sonar.withValues(alpha: 0.85) : p.frame
          ..style = PaintingStyle.stroke
          ..strokeWidth = lit ? 1.6 : 1.2,
      );
      // A highlight just inside the top edge.
      if (!pressed) {
        canvas.drawLine(
          Offset(radius, 2.2),
          Offset(size.width - radius, 2.2),
          Paint()
            ..color = p.text.withValues(alpha: 0.10)
            ..strokeWidth = 1,
        );
      }
    }
    if (!rivets) return;
    final inset = squareTop ? 9.0 : math.min(8.0, size.height * 0.2);
    final spots = squareTop
        ? [
            for (var x = inset; x <= size.width - inset + 1; x += 46)
              Offset(x, size.height - 7),
          ]
        : [
            Offset(inset, inset),
            Offset(size.width - inset, inset),
            Offset(inset, size.height - inset),
            Offset(size.width - inset, size.height - inset),
          ];
    for (final spot in spots) {
      canvas.drawCircle(
        spot + const Offset(0.6, 0.8),
        1.9,
        Paint()..color = Colors.black.withValues(alpha: 0.45),
      );
      canvas.drawCircle(spot, 1.7, Paint()..color = p.rivet);
      canvas.drawCircle(
        spot - const Offset(0.5, 0.5),
        0.6,
        Paint()..color = p.text.withValues(alpha: 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(HullPlatePainter old) =>
      old.lit != lit ||
      old.pressed != pressed ||
      old.radius != radius ||
      old.rivets != rivets ||
      old.palette.plate != palette.plate ||
      old.palette.sonar != palette.sonar;
}

/// One control under the sea: a hull-plate button with an icon, a
/// stencilled label and, for a mode, a lamp that is lit while it is on.
/// It fills an equal share of its row.
class NavalButton extends StatelessWidget {
  const NavalButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    required this.semanticLabel,
    this.enabled = true,
    this.active = false,
    this.lamp,
    this.tag,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// What a screen reader says ("Buoy mode, on").
  final String semanticLabel;

  /// False dims the button and stops it reacting.
  final bool enabled;

  /// True lights the plate's edge (the mode that is in use).
  final bool active;

  /// For a mode: true shows a lit lamp, false an unlit one. Null shows no
  /// lamp.
  final bool? lamp;

  /// A small word on the corner: "ON", "AD", "3 FREE".
  final String? tag;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final palette = NavalPalette.of(colors);
    final fg = active ? colors.accent : colors.text;
    final plate = HullPlate(
      lit: active,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SizedBox(
        height: 50,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: fg, size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: StencilText(
                  label,
                  size: 12.5,
                  color: fg,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            if (lamp != null) ...[
              const SizedBox(width: 7),
              // The lamp: lit while the mode is on.
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: lamp! ? colors.accent : palette.plateDark,
                  border: Border.all(
                    color: lamp! ? colors.text : palette.rivet,
                    width: 1,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    final button = Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: enabled ? onTap : null,
                child: plate,
              ),
            ),
            if (tag != null)
              Positioned(
                right: 4,
                top: -7,
                child: IgnorePointer(
                  child: ActionBadge(text: tag!, filled: active || _free),
                ),
              ),
          ],
        ),
      ),
    );
    return Expanded(
      child: Semantics(
        label: semanticLabel,
        button: true,
        enabled: enabled,
        onTap: enabled ? onTap : null,
        excludeSemantics: true,
        child: tooltip == null
            ? button
            : Tooltip(message: tooltip!, child: button),
      ),
    );
  }

  /// Free sonar scans are worth pointing out.
  bool get _free => tag != null && tag!.endsWith('FREE');
}

/// The small button under a sea that can be zoomed: "show the whole sea"
/// or "back to the ship", whichever [action] is.
class SeaViewButton extends StatelessWidget {
  const SeaViewButton({
    super.key,
    required this.action,
    required this.onTap,
    this.enabled = true,
  });

  final SeaViewAction action;
  final VoidCallback onTap;
  final bool enabled;

  static const width = 44.0;
  static const height = 34.0;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final whole = action == SeaViewAction.showWhole;
    final label = whole ? 'Show the whole sea' : 'Back to the ship';
    return Semantics(
      label: label,
      button: true,
      enabled: enabled,
      onTap: enabled ? onTap : null,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const ValueKey('sea-view-button'),
              borderRadius: BorderRadius.circular(9),
              onTap: enabled ? onTap : null,
              child: HullPlate(
                radius: 9,
                rivets: false,
                padding: EdgeInsets.zero,
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Icon(
                    whole
                        ? Icons.zoom_out_map_rounded
                        : Icons.my_location_rounded,
                    size: 19,
                    color: colors.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
