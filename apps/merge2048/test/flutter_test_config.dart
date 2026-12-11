import 'dart:async';

import 'package:game_core/game_core.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AmbientMotion.enabled = false;
  await testMain();
}
