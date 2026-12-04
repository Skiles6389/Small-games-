import 'dart:async';

import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../widgets/naval_chrome.dart';
import 'game_screen.dart';

/// How long a game may take to get ready before the screen says what it
/// is waiting for.
const chartingNoticeAfter = Duration(milliseconds: 250);

/// Opens the game screen once [controller] is ready.
///
/// Laying the mines of even the biggest sea takes about a thousandth of a
/// second, so the game normally just opens. Should it ever take a moment
/// (a slow phone, an unlucky board), a small "Charting the minefield…"
/// notice comes up after [chartingNoticeAfter] and stays until the board
/// is there. Taps do nothing meanwhile.
Future<void> openGame(
  BuildContext context,
  Future<GameController> controller, {
  bool replace = false,
}) async {
  final navigator = Navigator.of(context);
  final overlay = navigator.overlay;
  OverlayEntry? notice;
  final timer = Timer(chartingNoticeAfter, () {
    final entry = OverlayEntry(builder: (_) => const ChartingNotice());
    notice = entry;
    overlay?.insert(entry);
  });
  final GameController ready;
  try {
    ready = await controller;
  } finally {
    timer.cancel();
    notice?.remove();
  }
  final route = calmPageRoute<void>(
    builder: (_) => GameScreen(controller: ready),
  );
  if (replace) {
    await navigator.pushReplacement(route);
  } else {
    await navigator.push(route);
  }
}

/// "Charting the minefield…", over a dimmed screen, while a board is
/// being made (see [openGame]).
class ChartingNotice extends StatelessWidget {
  const ChartingNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          const ModalBarrier(dismissible: false, color: Color(0x99000000)),
          Center(
            child: Semantics(
              liveRegion: true,
              container: true,
              child: HullPlate(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // A turning radar; it holds still for players who asked
                    // for less motion.
                    if (still)
                      Icon(Icons.radar_rounded, size: 20, color: colors.accent)
                    else
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: colors.accent,
                        ),
                      ),
                    const SizedBox(width: 14),
                    Flexible(
                      child: Text(
                        'Charting the minefield…',
                        style: TextStyle(
                          fontSize: 15,
                          color: colors.text,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
