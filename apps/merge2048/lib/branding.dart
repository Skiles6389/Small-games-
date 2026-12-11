// ============================================================================
//  THE GAME'S NAME: CHANGE IT HERE
// ============================================================================
//
//  To rename the game:
//
//    1. Change the names below.
//    2. Run, from apps/merge2048:   dart run tool/apply_branding.dart
//
//  Step 2 copies the name into the files that phones and browsers read
//  before the game starts (they can not read this file):
//
//    android/app/src/main/AndroidManifest.xml
//    ios/Flutter/Store.xcconfig
//    web/index.html
//    web/manifest.json
//
//  A test (test/branding_test.dart) fails if any of them is left behind.
// ============================================================================

/// The short name: the home screen title and the name under the app icon.
const gameTitle = '2048: Gem Merge';

/// Optional second half. Empty for a one-line working title.
const gameSubtitle = '';

/// "2048: Gem Merge" (or "Title: Subtitle" once a subtitle is set).
const gameFullTitle = gameTitle;

/// One line for browsers and app listings.
const gameDescription =
    'Swipe gems on a jewelry-box board. Match matching jewels to grow '
    'rarer stones — reach the diamond at 2048.';
