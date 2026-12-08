// ============================================================================
//  WHO PUBLISHES THE GAME, AND UNDER WHAT NAMES: THE ONE FILE TO EDIT
// ============================================================================
//
//  Everything the App Store, the phone and the privacy and support pages
//  need to know about the publisher is here, and only here.
//
//  After changing anything in this file, run this once from apps/sudoku:
//
//      dart run tool/apply_store_config.dart
//
//  It copies the values into the files that Xcode and the web site read
//  (they can not read Dart). test/store_config_test.dart fails if that
//  step was forgotten, so a half-finished change can not slip through.
//
//  (The ad UNIT ids are in lib/ad_config.dart. This file is plain Dart
//  with no imports, so that the tool can read it.)
// ============================================================================

abstract final class StoreConfig {
  // ---- Names ---------------------------------------------------------------

  /// The name under the icon on the phone. Keep it short (about 12
  /// letters at most), or iOS cuts it off.
  static const displayName = 'Sudoku';

  /// The game's name on the privacy and support pages. Same as the App
  /// Store name in store/listing.md. The name under the icon is
  /// [displayName], which stays short.
  static const publicName = 'Rainfall Sudoku: Calm Daily';

  // ---- Who is behind it ------------------------------------------------------

  /// The studio: the brand players see on the pages and in Settings.
  static const studioName = 'CnG Productions';

  /// The legal seller: whoever holds the Apple Developer account. For an
  /// individual account that is a person's name, and Apple shows it on
  /// the App Store page. If the account becomes a company's (an LLC),
  /// change this one line to the company's name.
  static const sellerName = 'Chris Skiles';

  /// Where players can write. It is shown on the privacy and support
  /// pages.
  ///
  /// THIS IS A PLACEHOLDER (".example" addresses reach nobody). Put a
  /// real address here before the game is sent to Apple for review.
  static const contactEmail = 'support@cngproductions.example';

  // ---- Identity in the stores -------------------------------------------------

  /// The app's id at Apple. It can never be changed once the app exists
  /// in App Store Connect.
  static const iosBundleId = 'com.cngproductions.sudoku';

  /// The one-time "Remove Ads" purchase, as it must be named when it is
  /// created in App Store Connect (type: Non-Consumable).
  static const removeAdsProductId = 'com.cngproductions.sudoku.removeads';

  // ---- AdMob app ids -------------------------------------------------------------
  //
  // The two APP ids (the ones with a `~`). Phones read them before the
  // game starts. These are GOOGLE'S OFFICIAL TEST IDS: replace them with
  // the ids AdMob gives you, together with the ad unit ids in
  // lib/ad_config.dart.

  static const admobAppIdIos = 'ca-app-pub-3940256099942544~1458002511';
  static const admobAppIdAndroid = 'ca-app-pub-3940256099942544~3347511713';

  // ---- Web pages -------------------------------------------------------------------

  /// Where the privacy and support pages are published (GitHub Pages, by
  /// .github/workflows/deploy-pages.yml). No slash at the end.
  static const siteUrl = 'https://skiles6389.github.io/Small-games-/sudoku';

  /// When the privacy policy last changed, as it is printed on the page.
  static const privacyPolicyDate = 'December 8, 2026';
}

/// The privacy policy. Apple requires this link in App Store Connect and
/// inside the app (it is in Settings).
const privacyPolicyUrl = '${StoreConfig.siteUrl}/privacy/';

/// The support page. Apple requires this link in App Store Connect.
const supportUrl = '${StoreConfig.siteUrl}/support/';
