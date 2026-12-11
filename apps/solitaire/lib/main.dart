import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_config.dart';
import 'app.dart';
import 'engine/klondike.dart';
import 'theme/vintage_casino.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phones stay in portrait. Browsers ignore this.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Phones get real (for now: test) AdMob ads; the web gets placeholders.
  final services = await GameServices.create(
    gameId: KlondikeGame.gameId,
    // In a browser this game is served from the same site as the others, so
    // it keeps its settings under its own name.
    ownSettings: true,
    adConfig: solitaireAdConfig,
    themes: solitaireThemes,
    removeAdsProductId: 'com.cngproductions.solitaire.removeads',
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
    SolitaireApp(
      services: services,
      introBuilder: (app) => StudioIntro(logo: logo, child: app),
    ),
  );
}
