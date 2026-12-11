import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_config.dart';
import 'app.dart';
import 'game/merge_game.dart';
import 'store_config.dart';
import 'theme/gem_merge.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final services = await GameServices.create(
    gameId: MergeGame.gameId,
    ownSettings: true,
    adConfig: merge2048AdConfig,
    themes: merge2048Themes,
    removeAdsProductId: StoreConfig.removeAdsProductId,
  );
  ui.Image? logo;
  try {
    logo = await StudioLogo.load();
  } on Object {
    // Opening screen reads it a frame later if needed.
  }
  runApp(
    Merge2048App(
      services: services,
      introBuilder: (app) => StudioIntro(logo: logo, child: app),
    ),
  );
}
