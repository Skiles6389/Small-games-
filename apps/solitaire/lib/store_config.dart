// ============================================================================
//  WHO PUBLISHES THE GAME, AND UNDER WHAT NAMES: THE ONE FILE TO EDIT
// ============================================================================
//
//  Store identity for Solitaire. Keep AdMob APP ids here in sync with
//  lib/ad_config.dart and ios/Flutter/Store.xcconfig.
// ============================================================================

abstract final class StoreConfig {
  /// The name under the icon on the phone.
  static const displayName = 'Solitaire';

  /// The game's public name (listings / pages).
  static const publicName = 'Solitaire: Classic Klondike';

  static const studioName = 'CnG Productions';
  static const sellerName = 'Chris Skiles';

  /// Placeholder until a real inbox is ready for App Review.
  static const contactEmail = 'support@cngproductions.example';

  /// The app's id at Apple. It can never be changed once the app exists
  /// in App Store Connect. Android uses the same applicationId.
  static const iosBundleId = 'com.cngproductions.solitaire';

  static const removeAdsProductId = 'com.cngproductions.solitaire.removeads';

  // GOOGLE'S OFFICIAL TEST APP IDS — replace before review.
  static const admobAppIdIos = 'ca-app-pub-3940256099942544~1458002511';
  static const admobAppIdAndroid = 'ca-app-pub-3940256099942544~3347511713';
}
