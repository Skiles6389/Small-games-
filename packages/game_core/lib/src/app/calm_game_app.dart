import 'package:material_ui/material_ui.dart';

import '../services/game_services.dart';
import '../settings/settings_controller.dart';
import '../theme/calm_theme.dart';
import '../widgets/how_to_play.dart';
import '../widgets/text_scale.dart';

/// The app shell every game in the family shares: the calm dark theme (and
/// the player's color theme), larger-text support, a phone-like column on
/// wide screens, and the "How to play" cards on the very first launch.
///
/// A game supplies its name, its tutorial cards and its home screen.
class CalmGameApp extends StatefulWidget {
  const CalmGameApp({
    super.key,
    required this.services,
    required this.title,
    required this.tutorialPages,
    required this.homeBuilder,
    this.clock,
    this.surroundBuilder,
    this.introBuilder,
  });

  /// The widest the app's column gets. On a wider screen it sits in the
  /// middle.
  static const columnWidth = 520.0;

  final GameServices services;

  /// The app's name, as the phone or browser shows it.
  final String title;

  /// The cards shown before the first game.
  final List<TutorialPage> tutorialPages;

  /// Builds the home screen. It is given the clock to read "today" from.
  final Widget Function(BuildContext context, DateTime Function() clock)
  homeBuilder;

  /// Overrides "now" (used by tests to pin the daily puzzle's date).
  final DateTime Function()? clock;

  /// Builds something to show behind and beside the app's column, filling
  /// the whole window (on tablets and desktop browsers the column leaves
  /// room at its sides). Without one, that room is plain background.
  final WidgetBuilder? surroundBuilder;

  /// Wraps the whole app in an opening screen (see `StudioIntro`), which
  /// shows itself first and then gives way to the app it was handed.
  /// Without one, the app opens straight away.
  final Widget Function(Widget app)? introBuilder;

  @override
  State<CalmGameApp> createState() => _CalmGameAppState();
}

class _CalmGameAppState extends State<CalmGameApp> with WidgetsBindingObserver {
  GameServices get _services => widget.services;

  /// The color theme in use. Only a change of theme rebuilds the app.
  late CalmThemeOption _theme = _services.theme;

  Listenable get _themeSources =>
      Listenable.merge([_services.settings, _services.rewards]);

  @override
  void initState() {
    super.initState();
    _themeSources.addListener(_onThemeMaybeChanged);
    // The game's background sound (if it has one) plays while the game is
    // open and in front, and not in the player's pocket.
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _services.ambience
      ..setInFront(state == null || state == AppLifecycleState.resumed)
      ..open();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _services.ambience.setInFront(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _services.ambience.close();
    _themeSources.removeListener(_onThemeMaybeChanged);
    super.dispose();
  }

  void _onThemeMaybeChanged() {
    final theme = _services.theme;
    if (theme.id != _theme.id) setState(() => _theme = theme);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CalmTheme.of(_theme);
    return GameServicesScope(
      services: _services,
      child: MaterialApp(
        title: widget.title,
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: theme,
        themeMode: ThemeMode.dark,
        builder: (context, child) {
          // On tablets and desktop browsers, keep a phone-like column.
          final column = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CalmGameApp.columnWidth,
              ),
              child: CalmTextScale(settings: _services.settings, child: child!),
            ),
          );
          final surround = widget.surroundBuilder;
          final app = ColoredBox(
            color: CalmColors.of(context).background,
            child: surround == null
                ? column
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Builder(builder: surround),
                      column,
                    ],
                  ),
          );
          final intro = widget.introBuilder;
          return _ReducedMotion(
            settings: _services.settings,
            // A browser plays no sound before the player has touched the
            // page; the first touch lets a background sound try again.
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => _services.ambience.nudge(),
              child: intro == null ? app : intro(app),
            ),
          );
        },
        home: _FirstScreen(
          clock: widget.clock ?? DateTime.now,
          tutorialPages: widget.tutorialPages,
          homeBuilder: widget.homeBuilder,
        ),
      ),
    );
  }
}

/// Applies the "Reduce motion" setting to everything below it, on top of
/// the phone's own setting. Widgets ask
/// `MediaQuery.disableAnimationsOf(context)` and get the two combined.
class _ReducedMotion extends StatelessWidget {
  const _ReducedMotion({required this.settings, required this.child});

  final SettingsController settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final media = MediaQuery.of(context);
        if (!settings.reduceMotion || media.disableAnimations) return child;
        return MediaQuery(
          data: media.copyWith(disableAnimations: true),
          child: child,
        );
      },
    );
  }
}

/// Shows the "How to play" cards the very first time, then the home screen.
class _FirstScreen extends StatefulWidget {
  const _FirstScreen({
    required this.clock,
    required this.tutorialPages,
    required this.homeBuilder,
  });

  final DateTime Function() clock;
  final List<TutorialPage> tutorialPages;
  final Widget Function(BuildContext context, DateTime Function() clock)
  homeBuilder;

  @override
  State<_FirstScreen> createState() => _FirstScreenState();
}

class _FirstScreenState extends State<_FirstScreen> {
  bool? _showTutorial;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _showTutorial ??= !GameServices.of(context).settings.tutorialSeen;
  }

  void _finishTutorial() {
    GameServices.of(context).settings.setTutorialSeen(true);
    setState(() => _showTutorial = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: _showTutorial!
          ? HowToPlayScreen(
              key: const ValueKey('tutorial'),
              pages: widget.tutorialPages,
              onDone: _finishTutorial,
            )
          : KeyedSubtree(
              key: const ValueKey('home'),
              child: widget.homeBuilder(context, widget.clock),
            ),
    );
  }
}

/// Opens a game's "How to play" cards on top of the current screen (used
/// by Settings).
Future<void> openHowToPlay(BuildContext context, List<TutorialPage> pages) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => HowToPlayScreen(
        pages: pages,
        doneLabel: 'Got it',
        onDone: () => Navigator.of(context).pop(),
      ),
    ),
  );
}
