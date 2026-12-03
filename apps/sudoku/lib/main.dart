import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_config.dart';
import 'app.dart';
import 'engine/sudoku_generator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phones stay in portrait. Browsers ignore this.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Phones get real (for now: test) AdMob ads; the web gets placeholders.
  final services = await GameServices.create(
    gameId: SudokuGenerator.gameId,
    // Sudoku was the first game, and its players' settings are saved under
    // the plain shared name. Keep reading them from there.
    ownSettings: false,
    adConfig: sudokuAdConfig,
  );
  runApp(SudokuApp(services: services));
}
