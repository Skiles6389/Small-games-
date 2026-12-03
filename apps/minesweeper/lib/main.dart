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
  );
  runApp(MinefieldApp(services: services));
}
