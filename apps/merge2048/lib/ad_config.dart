import 'package:game_core/game_core.dart';

import 'store_config.dart';

// ============================================================================
//  ADVERTISING IDS: THE ONE FILE TO FILL IN BEFORE RELEASE
// ============================================================================
//
//  Right now every id below is one of GOOGLE'S OFFICIAL TEST IDS. They show
//  harmless test ads, earn no money and need no account.
//
//  This game is a separate app, so in AdMob it gets its own app entries and
//  its own ad units. Paste the ids AdMob gives you over the test ids below.
//
//  The two APP ids (the ones with a `~`) must also be pasted into the
//  platform files:
//
//    Android: android/app/src/main/AndroidManifest.xml
//    iOS:     ios/Flutter/Store.xcconfig  (ADMOB_APP_ID)
//
//  A test (test/ad_config_test.dart) fails if those files and this one ever
//  disagree.
// ============================================================================

const merge2048AdConfig = AdConfig(
  android: AdUnitIds(
    appId: StoreConfig.admobAppIdAndroid, // TEST id: replace
    banner: 'ca-app-pub-3940256099942544/9214589741', // TEST id: replace
    interstitial: 'ca-app-pub-3940256099942544/1033173712', // TEST id: replace
    rewarded: 'ca-app-pub-3940256099942544/5224354917', // TEST id: replace
  ),
  ios: AdUnitIds(
    appId: StoreConfig.admobAppIdIos, // TEST id: replace
    banner: 'ca-app-pub-3940256099942544/2435281174', // TEST id: replace
    interstitial: 'ca-app-pub-3940256099942544/4411468910', // TEST id: replace
    rewarded: 'ca-app-pub-3940256099942544/1712485313', // TEST id: replace
  ),
  testDeviceIds: [],
  adsIfConsentUnavailable: true,
);
