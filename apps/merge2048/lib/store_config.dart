// ============================================================================
//  WHO PUBLISHES THE GAME, AND UNDER WHAT NAMES: THE ONE FILE TO EDIT
// ============================================================================
//
//  Everything the App Store, the phone and the privacy and support pages
//  need to know about the publisher is here, and only here.
//
//  After changing anything in this file, run this once from apps/merge2048:
//
//      dart run tool/apply_store_config.dart
//
//  It copies the values into the files that Xcode and the web site read
//  (they can not read Dart). test/store_config_test.dart fails if that
//  step was forgotten, so a half-finished change can not slip through.
// ============================================================================

abstract final class StoreConfig {
  /// The name under the icon on the phone.
  static const displayName = '2048: Gem Merge';

  /// The game's name on the privacy and support pages.
  static const publicName = '2048: Gem Merge';

  static const studioName = 'CnG Productions';
  static const sellerName = 'Chris Skiles';

  /// Placeholder until a real inbox is ready for App Review.
  static const contactEmail = 'support@cngproductions.example';

  /// The app's id at Apple. It can never be changed once the app exists
  /// in App Store Connect.
  static const iosBundleId = 'com.cngproductions.merge2048';

  /// Same id on Android (applicationId), as requested for this game.
  static const androidApplicationId = 'com.cngproductions.merge2048';

  static const removeAdsProductId = 'com.cngproductions.merge2048.removeads';

  // GOOGLE'S OFFICIAL TEST APP IDS — replace before review.
  static const admobAppIdIos = 'ca-app-pub-3940256099942544~1458002511';
  static const admobAppIdAndroid = 'ca-app-pub-3940256099942544~3347511713';

  /// Where the privacy and support pages are published.
  static const siteUrl = 'https://skiles6389.github.io/Small-games-/2048';

  static const privacyPolicyDate = 'December 11, 2026';
}

/// The privacy policy. Apple requires this link in App Store Connect and
/// inside the app (it is in Settings).
const privacyPolicyUrl = '${StoreConfig.siteUrl}/privacy/';

/// The support page. Apple requires this link in App Store Connect.
const supportUrl = '${StoreConfig.siteUrl}/support/';
