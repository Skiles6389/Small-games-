import 'package:material_ui/material_ui.dart';

/// The family's gentle page transition: fade in while rising slightly.
Widget fadeSlide(Animation<double> animation, Widget child) {
  final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
  return FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: Tween(
        begin: const Offset(0, 0.03),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    ),
  );
}

/// A route that uses [fadeSlide]. Games use it to open their game screen
/// and their results.
PageRoute<T> calmPageRoute<T>({
  required WidgetBuilder builder,
  Duration duration = const Duration(milliseconds: 280),
  Duration reverseDuration = const Duration(milliseconds: 220),
}) {
  return PageRouteBuilder<T>(
    transitionDuration: duration,
    reverseTransitionDuration: reverseDuration,
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (_, animation, _, child) => fadeSlide(animation, child),
  );
}
