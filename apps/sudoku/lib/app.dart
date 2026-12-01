import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/tutorial.dart';

class SudokuApp extends StatelessWidget {
  const SudokuApp({super.key, required this.services, this.clock});

  final GameServices services;

  /// Overrides "now" (used by tests to pin the daily puzzle's date).
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return GameServicesScope(
      services: services,
      child: MaterialApp(
        title: 'Sudoku',
        debugShowCheckedModeBanner: false,
        theme: CalmTheme.build(),
        darkTheme: CalmTheme.build(),
        themeMode: ThemeMode.dark,
        builder: (context, child) => ColoredBox(
          color: CalmColors.calm.background,
          // On tablets and desktop browsers, keep a phone-like column.
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: CalmTextScale(settings: services.settings, child: child!),
            ),
          ),
        ),
        home: _FirstScreen(clock: clock ?? DateTime.now),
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
