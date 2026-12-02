import 'ad_config.dart';
import 'ad_service.dart';
// Google's ads SDK only exists on Android and iOS. On the web this picks a
// file that never mentions it, so the web build does not have to compile it.
import 'platform_ads_stub.dart'
    if (dart.library.io) 'platform_ads_io.dart'
    as platform;

/// The ad service for the device the app is running on:
///
/// * Android and iOS with an [AdConfig]: real AdMob ads.
/// * The web, desktop, or no config: labeled placeholders ([FakeAdService]).
AdService createAdService(AdConfig? config) => platform.createAdService(config);
