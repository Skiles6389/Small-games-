import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

import '../theme/calm_theme.dart';
import 'calm_scaffold.dart';

/// One card of a "How to play" tutorial.
@immutable
class TutorialPage {
  const TutorialPage({
    required this.title,
    required this.body,
    required this.illustration,
  });

  final String title;
  final String body;

  /// A small picture for the top of the card (any widget).
  final Widget illustration;
}

/// A short swipeable tutorial: a few cards with dots, "Skip" and "Next".
///
/// The screen does not decide what happens afterwards. [onDone] is called
/// when the player finishes or skips, so the caller can close it and
/// remember that it was seen.
class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({
    super.key,
    required this.pages,
    required this.onDone,
    this.title = 'How to play',
    this.doneLabel = 'Start playing',
  });

  final List<TutorialPage> pages;
  final VoidCallback onDone;
  final String title;

  /// Text of the button on the last card.
  final String doneLabel;

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _HowToPlayScreenState extends State<HowToPlayScreen> {
  final PageController _pages = PageController();
  int _index = 0;

  bool get _isLast => _index == widget.pages.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      widget.onDone();
    } else {
      _pages.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    return CalmScaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textMuted,
                          fontSize: 12,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    // Kept in the layout on the last card so nothing jumps.
                    Visibility.maintain(
                      visible: !_isLast,
                      child: TextButton(
                        onPressed: _isLast ? null : widget.onDone,
                        child: const Text('Skip'),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                // Lets a mouse drag the cards too (desktop browsers).
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: widget.pages.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) => _PageView(widget.pages[i]),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.pages.length; i++)
                    AnimatedContainer(
                      key: ValueKey('tutorial-dot-$i'),
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _index ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index ? colors.accent : colors.surfaceHigh,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _next,
                child: Text(_isLast ? widget.doneLabel : 'Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageView extends StatelessWidget {
  const _PageView(this.page);

  final TutorialPage page;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    // Scrolls if a small screen or larger text leaves too little room.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              page.illustration,
              const SizedBox(height: 36),
              Text(
                page.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w400),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  page.body,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
