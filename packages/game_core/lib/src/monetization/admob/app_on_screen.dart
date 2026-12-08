import 'package:flutter/widgets.dart';

/// Completes once the app is really in front of the player: its first
/// frame has been drawn and the phone says it is the active app. Then it
/// waits [settle] more, for the launch screen to have gone.
///
/// Apple's "Allow tracking?" prompt is only shown to an app that is on
/// screen and active. Asked a moment too early (while the app is still
/// launching) iOS silently shows nothing, and the answer stays "not
/// asked": a known reason for App Review to report that the prompt
/// never appeared. So the prompt waits for this.
///
/// If the app does not become active within [timeout] (it was opened and
/// left again at once), this completes anyway; the prompt is then tried
/// again at the next launch.
///
/// [firstFrame] is when the app has drawn its first frame (tests, which
/// draw nothing real, pass their own).
Future<void> whenAppIsOnScreen({
  Duration timeout = const Duration(seconds: 20),
  Duration settle = const Duration(milliseconds: 500),
  Duration checkEvery = const Duration(milliseconds: 100),
  Future<void>? firstFrame,
}) async {
  final binding = WidgetsBinding.instance;
  await (firstFrame ?? binding.waitUntilFirstFrameRasterized).timeout(
    timeout,
    onTimeout: () {},
  );
  var waited = Duration.zero;
  while (binding.lifecycleState != AppLifecycleState.resumed &&
      waited < timeout) {
    await Future<void>.delayed(checkEvery);
    waited += checkEvery;
  }
  await Future<void>.delayed(settle);
}
