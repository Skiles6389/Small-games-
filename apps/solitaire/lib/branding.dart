// ============================================================================
//  THE GAME'S NAME: CHANGE IT HERE
// ============================================================================
//
//  "Solitaire: Classic Klondike" is the working title. To rename the game:
//
//    1. Change the two names below.
//    2. Run, from apps/solitaire:   dart run tool/apply_branding.dart
//
//  Step 2 copies the name into the files that phones and browsers read
//  before the game starts (they can not read this file):
//
//    android/app/src/main/AndroidManifest.xml   (name under the icon)
//    ios/Flutter/Store.xcconfig                 (name under the icon;
//                                                Info.plist reads
//                                                $(APP_DISPLAY_NAME))
//    web/index.html                             (browser tab, loading screen)
//    web/manifest.json                          (name when added to a phone's
//                                                home screen)
//
//  A test (test/branding_test.dart) fails if any of them is left behind.
//
//  The folder (apps/solitaire) and the Android / iOS ids
//  (com.cngproductions.solitaire in lib/store_config.dart) deliberately do
//  not contain the display title, so they never need to change when renaming.
// ============================================================================

/// The short name: the home screen title and the name under the app icon.
const gameTitle = 'Solitaire';

/// The second half of the full title.
const gameSubtitle = 'Classic Klondike';

/// "Solitaire: Classic Klondike"
const gameFullTitle = '$gameTitle: $gameSubtitle';

/// One line for browsers and app listings.
const gameDescription =
    'Classic Klondike solitaire on a vintage casino felt. Draw 1 or 3, '
    'unlimited undo, a daily deal, and a cascade when you win.';
