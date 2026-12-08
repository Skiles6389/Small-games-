import 'package:game_core/game_core.dart';

import 'store_config.dart';

// ============================================================================
//  ADVERTISING IDS: THE ONE FILE TO FILL IN BEFORE RELEASE
// ============================================================================
//
//  Right now every id below is one of GOOGLE'S OFFICIAL TEST IDS. They show
//  harmless test ads, earn no money and need no account.
//
//  To earn real money, create a free AdMob account, add this app for Android
//  and for iOS, create one Banner, one Interstitial and one Rewarded ad unit
//  for each, and paste the ids AdMob gives you over the test ids below.
//  The README ("Ads: what to do before release") walks through it.
//
//  The two APP ids (the ones with a `~`) are in lib/store_config.dart,
//  because Android and iOS read them before the game starts:
//
//    Paste them into lib/store_config.dart, then run
//    `dart run tool/apply_store_config.dart`. It writes them where the
//    phones look: ios/Flutter/Store.xcconfig (which Info.plist reads) and
//    android/app/src/main/AndroidManifest.xml.
//
//  Tests (test/ad_config_test.dart, test/store_config_test.dart) fail if
//  those files and this one ever disagree, so a half-finished change can
//  not slip through.
//
//  Good to know:
//  * Debug builds always show test ads, whatever is written here, so you
//    can never tap one of your own real ads by accident while developing.
//  * Never tap your own real ads in a release build either: AdMob closes
//    accounts for that. Add your phone to `testDeviceIds` instead.
// ============================================================================

const sudokuAdConfig = AdConfig(
  android: AdUnitIds(
    appId: StoreConfig.admobAppIdAndroid,
    banner: 'ca-app-pub-3940256099942544/9214589741', // TEST id: replace
    interstitial: 'ca-app-pub-3940256099942544/1033173712', // TEST id: replace
    rewarded: 'ca-app-pub-3940256099942544/5224354917', // TEST id: replace
  ),
  ios: AdUnitIds(
    appId: StoreConfig.admobAppIdIos,
    banner: 'ca-app-pub-3940256099942544/2435281174', // TEST id: replace
    interstitial: 'ca-app-pub-3940256099942544/4411468910', // TEST id: replace
    rewarded: 'ca-app-pub-3940256099942544/1712485313', // TEST id: replace
  ),

  // Phones that should get test ads even in a release build. The ads SDK
  // prints each phone's id in its log the first time it asks for an ad.
  testDeviceIds: [],

  // If Google's consent check can not be completed (offline, or no consent
  // message set up in AdMob yet): true = show non-personalized ads anyway,
  // false = show no ads until the check works.
  adsIfConsentUnavailable: true,
);
