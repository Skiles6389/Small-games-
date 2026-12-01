import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/tutorial.dart';

class SudokuApp extends StatefulWidget {
  const SudokuApp({super.key, required this.services, this.clock});

  final GameServices services;

  /// Overrides "now" (used by tests to pin the daily puzzle's date).
  final DateTime Function()? clock;

  @override
  State<SudokuApp> createState() => _SudokuAppState();
}

class _SudokuAppState extends State<SudokuApp> {
  GameServices get _services => widget.services;

  /// The color theme in use. Only a change of theme rebuilds the app.
  late CalmThemeOption _theme = _services.theme;

  Listenable get _themeSources =>
      Listenable.merge([_services.settings, _services.rewards]);

  @override
  void initState() {
    super.initState();
    _themeSources.addListener(_onThemeMaybeChanged);
  }

  @override
  void dispose() {
    _themeSources.removeListener(_onThemeMaybeChanged);
    super.dispose();
  }

  void _onThemeMaybeChanged() {
    final theme = _services.theme;
    if (theme.id != _theme.id) setState(() => _theme = theme);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CalmTheme.build(_theme.colors);
    return GameServicesScope(
      services: _services,
      child: MaterialApp(
        title: 'Sudoku',
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: theme,
        themeMode: ThemeMode.dark,
        builder: (context, child) => ColoredBox(
          color: CalmColors.of(context).background,
          // On tablets and desktop browsers, keep a phone-like column.
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: CalmTextScale(settings: _services.settings, child: child!),
            ),
          ),
        ),
        home: _FirstScreen(clock: widget.clock ?? DateTime.now),
      ),
    );
  }
}

/// Shows the "How to play" cards the very first time, then the home screen.
class _FirstScreen extends StatefulWidget {
  const _FirstScreen({required this.clock});

  final DateTime Function() clock;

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
              pages: sudokuTutorialPages,
              onDone: _finishTutorial,
            )
          : HomeScreen(key: const ValueKey('home'), clock: widget.clock),
    );
  }
}
