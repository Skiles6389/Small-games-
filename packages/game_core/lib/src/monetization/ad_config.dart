import 'package:flutter/foundation.dart';

/// The AdMob ids of one app on one platform.
@immutable
class AdUnitIds {
  const AdUnitIds({
    required this.appId,
    required this.banner,
    required this.interstitial,
    required this.rewarded,
  });

  /// Google's own demo ids for Android. They always serve harmless test
  /// ads and can never earn money or get an account into trouble.
  /// https://developers.google.com/admob/android/test-ads
  static const googleTestAndroid = AdUnitIds(
    appId: 'ca-app-pub-3940256099942544~3347511713',
    banner: 'ca-app-pub-3940256099942544/9214589741',
    interstitial: 'ca-app-pub-3940256099942544/1033173712',
    rewarded: 'ca-app-pub-3940256099942544/5224354917',
  );

  /// Google's own demo ids for iOS.
  /// https://developers.google.com/admob/ios/test-ads
  static const googleTestIos = AdUnitIds(
    appId: 'ca-app-pub-3940256099942544~1458002511',
    banner: 'ca-app-pub-3940256099942544/2435281174',
    interstitial: 'ca-app-pub-3940256099942544/4411468910',
    rewarded: 'ca-app-pub-3940256099942544/1712485313',
  );

  /// Every id Google publishes for testing starts with this account number.
  static const googleTestPublisher = 'ca-app-pub-3940256099942544';

  /// The app id (has a `~` in it). It must ALSO be written in the platform
  /// file: AndroidManifest.xml on Android, Info.plist on iOS.
  final String appId;

  /// Ad unit for the small anchored adaptive banner (has a `/` in it).
  final String banner;

  /// Ad unit for the full-screen ad between games.
  final String interstitial;

  /// Ad unit for the rewarded video (extra life, hints).
  final String rewarded;

  List<String> get all => [appId, banner, interstitial, rewarded];

  /// True while every id is still one of Google's test ids.
  bool get isGoogleTestIds =>
      all.every((id) => id.startsWith(googleTestPublisher));

  /// The same app, but with Google's test ad units.
  AdUnitIds withTestUnits(AdUnitIds test) => AdUnitIds(
    appId: appId,
    banner: test.banner,
    interstitial: test.interstitial,
    rewarded: test.rewarded,
  );
}

/// Everything the ad system needs to know about one game.
///
/// Each game keeps one of these in a single, clearly marked file (for
/// Sudoku: `apps/sudoku/lib/ad_config.dart`).
@immutable
class AdConfig {
  const AdConfig({
    required this.android,
    required this.ios,
    this.testDeviceIds = const [],
    this.adsIfConsentUnavailable = true,
  });

  /// Only Google's test ids: safe for development, earns nothing.
  static const googleTest = AdConfig(
    android: AdUnitIds.googleTestAndroid,
    ios: AdUnitIds.googleTestIos,
  );

  final AdUnitIds android;
  final AdUnitIds ios;

  /// Phones that should always get test ads, even in a release build
  /// (the id is printed in the device log by the ads SDK). Use this for
  /// your own phone so you never tap a real ad by accident.
  final List<String> testDeviceIds;

  /// What to do when the consent check itself cannot be completed (the
  /// phone is offline, or no consent message is set up in AdMob yet).
  ///
  /// * true: still ask for ads, but only non-personalized ones.
  /// * false: show no ads until the check works.
  ///
  /// When the check works and says consent is required but not given, no
  /// ads are requested either way.
  final bool adsIfConsentUnavailable;

  /// True while both platforms still use Google's test ids.
  bool get usesOnlyTestIds => android.isGoogleTestIds && ios.isGoogleTestIds;

  /// The ids to use on [platform].
  ///
  /// With [forceTestUnits] (debug builds), Google's test ad units are used
  /// whatever the config says, so a developer build can never show (and
  /// accidentally tap) a real ad.
  AdUnitIds unitsFor(TargetPlatform platform, {bool forceTestUnits = false}) {
    final isIos = platform == TargetPlatform.iOS;
    final ids = isIos ? ios : android;
    if (!forceTestUnits) return ids;
    return ids.withTestUnits(
      isIos ? AdUnitIds.googleTestIos : AdUnitIds.googleTestAndroid,
    );
  }
}
