import 'package:material_ui/material_ui.dart';

import '../ad_service.dart';

/// What the consent check found out.
@immutable
class ConsentOutcome {
  const ConsentOutcome({
    required this.canRequestAds,
    this.privacyOptionsRequired = false,
    this.checkFailed = false,
  });

  /// True when consent is not needed here, or the player has answered.
  final bool canRequestAds;

  /// True when the player must be able to reopen their privacy choices.
  final bool privacyOptionsRequired;

  /// True when the check could not be completed at all (offline, or no
  /// consent message set up for this app), so nothing is known.
  final bool checkFailed;
}

/// A banner size the ad network picked for a given width.
@immutable
class SdkBannerSize {
  const SdkBannerSize(this.width, this.height, {this.native});

  final double width;
  final double height;

  /// The ad network's own size object (opaque to everyone else).
  final Object? native;
}

/// A loaded banner ad.
abstract class SdkBanner {
  /// The widget that shows the ad. It is exactly [SdkBannerSize] big.
  Widget get view;

  void dispose();
}

/// A loaded full-screen ad.
abstract class SdkInterstitial {
  /// Shows the ad. Completes when it is closed (or could not be shown).
  Future<void> show();

  void dispose();
}

/// A loaded rewarded video.
abstract class SdkRewarded {
  /// Shows the video. Completes when it is closed, saying whether the
  /// reward was earned ([RewardedAdResult.unavailable] if it could not be
  /// shown at all).
  Future<RewardedAdResult> show();

  void dispose();
}

/// The few things `AdMobAdService` needs from the real ads SDK.
///
/// Keeping them behind this small interface means all the decisions (when
/// to ask for consent, when an ad counts as earned, what to do when
/// nothing loads) can be tested without a phone. `GoogleAdsSdk` is the real
/// implementation.
abstract class AdsSdk {
  /// Asks Google's consent service what applies to this player and, if a
  /// consent form is required, shows it and waits for the answer.
  Future<ConsentOutcome> gatherConsent();

  /// Shows the form where the player can change their privacy choices,
  /// then reports the consent state again.
  Future<ConsentOutcome> showPrivacyOptions();

  /// On iPhones, shows Apple's "Allow tracking?" prompt if it has not been
  /// answered yet. Returns true if ads may be personalized. Always true on
  /// Android, which has no such prompt.
  Future<bool> requestTrackingPermission();

  /// Starts the ads SDK. Must be called before any ad is loaded.
  Future<void> initialize({List<String> testDeviceIds = const []});

  /// The size of a small anchored adaptive banner for a screen [width]
  /// logical pixels wide, or null if the SDK cannot say.
  Future<SdkBannerSize?> anchoredBannerSize(int width);

  /// Loads a banner. Null if no ad could be loaded.
  Future<SdkBanner?> loadBanner({
    required String unitId,
    required SdkBannerSize size,
    required bool nonPersonalized,
  });

  /// Loads a full-screen ad. Null if no ad could be loaded.
  Future<SdkInterstitial?> loadInterstitial({
    required String unitId,
    required bool nonPersonalized,
  });

  /// Loads a rewarded video. Null if no ad could be loaded.
  Future<SdkRewarded?> loadRewarded({
    required String unitId,
    required bool nonPersonalized,
  });
}
