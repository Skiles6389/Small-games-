import 'dart:async';

import 'package:game_core/game_core.dart';

/// Runs before every test file in this folder.
///
/// The rainy theme's rain never stops falling. Tests wait "until nothing
/// moves", which would then never happen, so the endless motion is
/// switched off here: the rain is drawn still. Tests of the rain itself
/// (in game_core's `rain_test.dart`, and one in `rainy_test.dart` here) switch it back on.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AmbientMotion.enabled = false;
  await testMain();
}
