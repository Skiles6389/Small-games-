import 'dart:async';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import '../ad_service.dart';
import 'app_on_screen.dart';
import 'ads_sdk.dart';

/// The real thing: Google's Mobile Ads SDK (AdMob), its consent service
/// (UMP) and Apple's tracking prompt. Android and iOS only.
///
/// This file is the only place that touches those SDKs, and it is only
/// compiled into phone builds (see `platform_ads.dart`). It contains no
/// decisions, just the calls; the decisions are in `AdMobAdService`.
class GoogleAdsSdk implements AdsSdk {
  /// How long to wait for Google's consent service to answer.
  static const _consentTimeout = Duration(seconds: 12);

  /// How long after the game's first frame the opening screen is over
  /// (see `StudioIntro`: 1.2 s and a 0.3 s fade), with a little to spare.
  static const _afterOpening = Duration(milliseconds: 1800);

  Future<void>? _whenOnScreen;

  /// Completes when the game is on screen and its opening screen is over
  /// (see [whenAppIsOnScreen]). The wait happens once; after that this
  /// returns at once.
  Future<void> _onScreen() =>
      _whenOnScreen ??= whenAppIsOnScreen(settle: _afterOpening);

  @override
  Future<ConsentOutcome> gatherConsent() async {
    final updated = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => _complete(updated, true),
      (error) {
        debugPrint('[ads] consent check failed: ${error.message}');
        _complete(updated, false);
      },
    );
    final ok = await updated.future.timeout(
      _consentTimeout,
      onTimeout: () => false,
    );
    if (ok) {
      // Nothing is put in front of the player before the game is on
      // screen and its opening screen (the studio's logo, a second and a
      // half) is over. The questions that follow (Google's form, Apple's
      // tracking prompt) then appear over the game, not over the logo or
      // over a launch screen, where iOS may not show them at all.
      await _onScreen();
      // Shows the form only if one is required; otherwise returns at once.
      // No timeout here: the player may take as long as they like.
      final shown = Completer<void>();
      unawaited(
        ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (error != null) {
            debugPrint('[ads] consent form failed: ${error.message}');
          }
          if (!shown.isCompleted) shown.complete();
        }),
      );
      await shown.future;
    }
    return _consentState(checkFailed: !ok);
  }

  @override
  Future<ConsentOutcome> showPrivacyOptions() async {
    final closed = Completer<void>();
    unawaited(
      ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) {
          debugPrint('[ads] privacy options failed: ${error.message}');
        }
        if (!closed.isCompleted) closed.complete();
      }),
    );
    await closed.future;
    return _consentState(checkFailed: false);
  }

  static void _complete(Completer<bool> completer, bool value) {
    if (!completer.isCompleted) completer.complete(value);
  }

  Future<ConsentOutcome> _consentState({required bool checkFailed}) async {
    final info = ConsentInformation.instance;
    final canRequestAds = await info.canRequestAds();
    final options = await info.getPrivacyOptionsRequirementStatus();
    return ConsentOutcome(
      canRequestAds: canRequestAds,
      privacyOptionsRequired:
          options == PrivacyOptionsRequirementStatus.required,
      // A failed check with an answer left over from an earlier session
      // is not a failure: that answer still counts.
      checkFailed: checkFailed && !canRequestAds,
    );
  }

  @override
  Future<bool> requestTrackingPermission() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return true;
    try {
      var status = await AppTrackingTransparency.trackingAuthorizationStatus;
      if (status == TrackingStatus.notDetermined) {
        // Apple only shows the prompt to an app that is on screen and
        // active. Asked during launch, iOS shows nothing at all.
        await _onScreen();
        status = await AppTrackingTransparency.requestTrackingAuthorization();
      }
      return status == TrackingStatus.authorized ||
          status == TrackingStatus.notSupported;
    } on Object catch (error) {
      debugPrint('[ads] tracking prompt failed: $error');
      return false;
    }
  }

  @override
  Future<void> initialize({List<String> testDeviceIds = const []}) async {
    if (testDeviceIds.isNotEmpty) {
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(testDeviceIds: testDeviceIds),
      );
    }
    await MobileAds.instance.initialize();
  }

  static AdRequest _request(bool nonPersonalized) =>
      AdRequest(nonPersonalizedAds: nonPersonalized ? true : null);

  @override
  Future<SdkBannerSize?> anchoredBannerSize(int width) async {
    // The newer "large" anchored size can be much taller. A calm game wants
    // the small one (50-90 high, at most 15% of the screen), which this
    // method still gives.
    final size =
        // ignore: deprecated_member_use
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
    if (size == null) return null;
    return SdkBannerSize(
      size.width.toDouble(),
      size.height.toDouble(),
      native: size,
    );
  }

  @override
  Future<SdkBanner?> loadBanner({
    required String unitId,
    required SdkBannerSize size,
    required bool nonPersonalized,
  }) {
    final loaded = Completer<SdkBanner?>();
    final adSize =
        size.native as AdSize? ??
        AdSize(width: size.width.toInt(), height: size.height.toInt());
    final ad = BannerAd(
      adUnitId: unitId,
      size: adSize,
      request: _request(nonPersonalized),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!loaded.isCompleted) {
            loaded.complete(_GoogleBanner(ad as BannerAd, size));
          }
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('[ads] banner failed to load: ${error.message}');
          ad.dispose();
          if (!loaded.isCompleted) loaded.complete(null);
        },
      ),
    );
    unawaited(ad.load());
    return loaded.future;
  }

  @override
  Future<SdkInterstitial?> loadInterstitial({
    required String unitId,
    required bool nonPersonalized,
  }) {
    final loaded = Completer<SdkInterstitial?>();
    unawaited(
      InterstitialAd.load(
        adUnitId: unitId,
        request: _request(nonPersonalized),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) => loaded.complete(_GoogleInterstitial(ad)),
          onAdFailedToLoad: (error) {
            debugPrint('[ads] interstitial failed to load: ${error.message}');
            loaded.complete(null);
          },
        ),
      ),
    );
    return loaded.future;
  }

  @override
  Future<SdkRewarded?> loadRewarded({
    required String unitId,
    required bool nonPersonalized,
  }) {
    final loaded = Completer<SdkRewarded?>();
    unawaited(
      RewardedAd.load(
        adUnitId: unitId,
        request: _request(nonPersonalized),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) => loaded.complete(_GoogleRewarded(ad)),
          onAdFailedToLoad: (error) {
            debugPrint('[ads] rewarded failed to load: ${error.message}');
            loaded.complete(null);
          },
        ),
      ),
    );
    return loaded.future;
  }
}

class _GoogleBanner implements SdkBanner {
  _GoogleBanner(this._ad, this._size);

  final BannerAd _ad;
  final SdkBannerSize _size;

  @override
  Widget get view => SizedBox(
    width: _size.width,
    height: _size.height,
    child: AdWidget(ad: _ad),
  );

  @override
  void dispose() => unawaited(_ad.dispose());
}

class _GoogleInterstitial implements SdkInterstitial {
  _GoogleInterstitial(this._ad);

  final InterstitialAd _ad;

  @override
  Future<void> show() {
    final closed = Completer<void>();
    _ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) {
        if (!closed.isCompleted) closed.complete();
      },
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('[ads] interstitial failed to show: ${error.message}');
        if (!closed.isCompleted) closed.complete();
      },
    );
    unawaited(_ad.show());
    return closed.future;
  }

  @override
  void dispose() => unawaited(_ad.dispose());
}

class _GoogleRewarded implements SdkRewarded {
  _GoogleRewarded(this._ad);

  final RewardedAd _ad;

  @override
  Future<RewardedAdResult> show() {
    final closed = Completer<RewardedAdResult>();
    var earned = false;
    _ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) async {
        // The "reward earned" message normally comes first, but give it a
        // moment in case the two arrive the other way round.
        if (!earned) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        if (!closed.isCompleted) {
          closed.complete(
            earned ? RewardedAdResult.rewarded : RewardedAdResult.dismissed,
          );
        }
      },
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('[ads] rewarded failed to show: ${error.message}');
        if (!closed.isCompleted) closed.complete(RewardedAdResult.unavailable);
      },
    );
    unawaited(_ad.show(onUserEarnedReward: (_, _) => earned = true));
    return closed.future;
  }

  @override
  void dispose() => unawaited(_ad.dispose());
}
