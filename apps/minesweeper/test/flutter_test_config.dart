import 'dart:async';

import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/widgets/naval_art.dart';

/// Runs before every test file in this folder.
///
/// In the real game the sea never stops moving (waves, the ship bobbing,
/// the radar turning). Tests wait "until nothing moves", which would then
/// never happen, so the endless motion is switched off here. Everything
/// that has a beginning and an end (water opening, sonar pulses,
/// explosions, the all-clear) still plays in full. One test in
/// `sea_motion_test.dart` switches the moving sea back on to check it.
///
/// Laying the mines of a big board stops to let a frame be drawn if it
/// has been at it for a few thousandths of a second. In a test that would
/// depend on how busy the machine is, so here it never stops. (One test
/// in `engine_test.dart` makes it stop after every pass instead.)
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  NavalMotion.ambient = false;
  MineBoardGenerator.stepBudget = const Duration(days: 1);
  await testMain();
}
