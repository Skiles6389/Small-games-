import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import 'game_screen.dart';

/// Opens the Klondike table once [controller] is ready.
Future<void> openGame(
  BuildContext context,
  Future<GameController> controller, {
  bool replace = false,
}) async {
  final navigator = Navigator.of(context);
  final ready = await controller;
  final route = calmPageRoute<void>(
    builder: (_) => GameScreen(controller: ready),
  );
  if (replace) {
    await navigator.pushReplacement(route);
  } else {
    await navigator.push(route);
  }
}
