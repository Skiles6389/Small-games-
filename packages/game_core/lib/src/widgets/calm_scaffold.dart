import 'package:material_ui/material_ui.dart';

import '../theme/calm_theme.dart';

/// A page of the game: a [Scaffold] with the theme's backdrop behind it,
/// if the theme has one (see [CalmBackdrop]).
///
/// With a backdrop, the page and its app bar are see-through and the
/// picture shows wherever the page draws nothing itself. Each page has its
/// own copy of the picture, so pages slide and fade over each other the
/// way they always did.
class CalmScaffold extends StatelessWidget {
  const CalmScaffold({super.key, this.appBar, required this.body});

  final PreferredSizeWidget? appBar;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final backdrop = CalmBackdrop.of(context).builder;
    final theme = Theme.of(context);
    // The same shape with and without a backdrop, so that changing theme
    // does not rebuild the page from nothing (and lose its place in a
    // list).
    return Stack(
      fit: StackFit.expand,
      children: [
        if (backdrop == null)
          const SizedBox.shrink()
        else
          ColoredBox(
            color: CalmColors.of(context).background,
            child: Builder(builder: backdrop),
          ),
        Theme(
          data: backdrop == null
              ? theme
              : theme.copyWith(
                  appBarTheme: theme.appBarTheme.copyWith(
                    backgroundColor: Colors.transparent,
                  ),
                ),
          child: Scaffold(
            backgroundColor: backdrop == null ? null : Colors.transparent,
            appBar: appBar,
            body: body,
          ),
        ),
      ],
    );
  }
}
