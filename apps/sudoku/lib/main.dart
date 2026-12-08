import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_config.dart';
import 'app.dart';
import 'engine/sudoku_generator.dart';
import 'store_config.dart';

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
    // iPhones sell "Remove Ads" through the App Store. (Until the product
    // exists there, the button says it is not available yet.)
    removeAdsProductId: StoreConfig.removeAdsProductId,
    // Sudoku's own look is the rainy one, with soft rain to listen to.
    // The family's other themes stay on offer.
    themes: sudokuThemes,
    ambienceSound: sudokuAmbience,
  );
  // The studio's logo, decoded now so that the first frame can draw it:
  // the phone's own launch screen shows the same logo in the same place.
  ui.Image? logo;
  try {
    logo = await StudioLogo.load();
  } on Object {
    // (The opening screen reads it itself, a frame or two later.)
  }
  runApp(
    SudokuApp(
      services: services,
      introBuilder: (app) => StudioIntro(logo: logo, child: app),
    ),
  );
}
