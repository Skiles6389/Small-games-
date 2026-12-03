// ============================================================================
//  THE GAME'S NAME: CHANGE IT HERE
// ============================================================================
//
//  "Minefield: Naval Sweep" is a working title. To rename the game:
//
//    1. Change the two names below.
//    2. Run, from apps/minesweeper:   dart run tool/apply_branding.dart
//
//  Step 2 copies the name into the four files that phones and browsers read
//  before the game starts (they can not read this file):
//
//    android/app/src/main/AndroidManifest.xml   (name under the icon)
//    ios/Runner/Info.plist                      (name under the icon)
//    web/index.html                             (browser tab, loading screen)
//    web/manifest.json                          (name when added to a phone's
//                                                home screen)
//
//  A test (test/branding_test.dart) fails if any of them is left behind.
//
//  The folder (apps/minesweeper), the package name and the app ids
//  (com.smallgames.minesweeper) deliberately do not contain the title, so
//  they never need to change.
// ============================================================================

/// The short name: the home screen title and the name under the app icon.
const gameTitle = 'Minefield';

/// The second half of the full title.
const gameSubtitle = 'Naval Sweep';

/// "Minefield: Naval Sweep"
const gameFullTitle = '$gameTitle: $gameSubtitle';

/// One line for browsers and app listings.
const gameDescription =
    'A calm, dark-mode minesweeper at sea. Mark every mine and keep the '
    'ship safe.';
