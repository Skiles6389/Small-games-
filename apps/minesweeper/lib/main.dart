import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_config.dart';
import 'app.dart';
import 'engine/board_generator.dart';
import 'sounds.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phones stay in portrait. Browsers ignore this.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // In a desktop browser the right mouse button drops a buoy, so the
  // browser's own right-click menu has to stay out of the way.
  if (kIsWeb) await BrowserContextMenu.disableContextMenu();
  // Phones get real (for now: test) AdMob ads; the web gets placeholders.
  final services = await GameServices.create(
    gameId: MineBoardGenerator.gameId,
    // In a browser this game is served from the same site as Sudoku, so it
    // keeps its settings under its own name instead of sharing Sudoku's.
    ownSettings: true,
    adConfig: minefieldAdConfig,
    // Waters cleared: the ship sounds her horn instead of the chime.
    feedbackSounds: minefieldSounds,
    themes: CalmThemes.caribbean,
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
    MinefieldApp(
      services: services,
      introBuilder: (app) => StudioIntro(logo: logo, child: app),
    ),
  );
}
