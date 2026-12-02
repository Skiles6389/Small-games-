import 'package:flutter/foundation.dart';

import 'ad_config.dart';
import 'ad_service.dart';
import 'admob/admob_ad_service.dart';
import 'admob/google_ads_sdk.dart';

/// Phones get real ads; desktop builds (and games without an ad config)
/// get the placeholders.
AdService createAdService(AdConfig? config) {
  final isPhone =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (config == null || !isPhone) return FakeAdService();
  return AdMobAdService.forThisDevice(sdk: GoogleAdsSdk(), config: config);
}
