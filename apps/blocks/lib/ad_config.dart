import 'package:game_core/game_core.dart';

// ============================================================================
//  ADVERTISING IDS: THE ONE FILE TO FILL IN BEFORE RELEASE
// ============================================================================
//
//  Right now every id below is one of GOOGLE'S OFFICIAL TEST IDS. They show
//  harmless test ads, earn no money and need no account.
//
//  This game is a separate app from Sudoku and Minefield, so in AdMob it
//  gets its own app entries (one for Android, one for iOS) and its own ad
//  units: one Banner, one Interstitial and one Rewarded for each. Paste the
//  ids AdMob gives you over the test ids below.
//
//  The two APP ids (the ones with a `~`) must also be pasted into the
//  platform files, because Android and iOS read them before the game starts:
//
//    Android: android/app/src/main/AndroidManifest.xml
//             (com.google.android.gms.ads.APPLICATION_ID)
//    iOS:     ios/Flutter/Store.xcconfig  (ADMOB_APP_ID) — Info.plist reads
//             $(ADMOB_APP_ID). Keep lib/store_config.dart in sync too.
//
//  A test (test/ad_config_test.dart) fails if those files and this one ever
//  disagree, so a half-finished change can not slip through.
//
//  Good to know:
//  * Debug builds always show test ads, whatever is written here, so you
//    can never tap one of your own real ads by accident while developing.
//  * Never tap your own real ads in a release build either: AdMob closes
//    accounts for that. Add your phone to `testDeviceIds` instead.
// ============================================================================

const blocksAdConfig = AdConfig(
  android: AdUnitIds(
    appId: 'ca-app-pub-3940256099942544~3347511713', // TEST id: replace
    banner: 'ca-app-pub-3940256099942544/9214589741', // TEST id: replace
    interstitial: 'ca-app-pub-3940256099942544/1033173712', // TEST id: replace
    rewarded: 'ca-app-pub-3940256099942544/5224354917', // TEST id: replace
  ),
  ios: AdUnitIds(
    appId: 'ca-app-pub-3940256099942544~1458002511', // TEST id: replace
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
