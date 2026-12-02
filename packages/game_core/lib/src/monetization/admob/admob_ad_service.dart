import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../ad_config.dart';
import '../ad_service.dart';
import '../banner_strip.dart';
import 'ads_sdk.dart';

/// Real ads from Google AdMob, behind the same [AdService] the games
/// already use.
///
/// This class holds the decisions; the calls into Google's SDK are in an
/// [AdsSdk] (`GoogleAdsSdk` on phones, a fake in tests). In order, at
/// start-up, without ever holding up the game:
///
/// 1. Ask Google's consent service what applies to this player and show
///    the consent form if one is required.
/// 2. On iPhones, show Apple's tracking prompt if it was never answered.
/// 3. Start the SDK and fetch a rewarded video and a full-screen ad ahead
///    of time, so they are ready when wanted.
///
/// Ads are only personalized when consent is known to be in place and
/// tracking was not refused. In every other case that still allows ads,
/// only non-personalized ads are requested.
class AdMobAdService implements AdService {
  AdMobAdService({
    required this.sdk,
    required this.units,
    this.testDeviceIds = const [],
    this.adsIfConsentUnavailable = true,
    this.loadTimeout = const Duration(seconds: 10),
    this.adLifetime = const Duration(minutes: 50),
    this.retryDelay = const Duration(seconds: 30),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Uses the ids for the platform the app is running on. Debug builds
  /// always get Google's test ad units.
  factory AdMobAdService.forThisDevice({
    required AdsSdk sdk,
    required AdConfig config,
  }) => AdMobAdService(
    sdk: sdk,
    units: config.unitsFor(defaultTargetPlatform, forceTestUnits: kDebugMode),
    testDeviceIds: config.testDeviceIds,
    adsIfConsentUnavailable: config.adsIfConsentUnavailable,
  );

  final AdsSdk sdk;
  final AdUnitIds units;
  final List<String> testDeviceIds;

  /// See [AdConfig.adsIfConsentUnavailable].
  final bool adsIfConsentUnavailable;

  /// The longest a player waits for a video that was not ready yet.
  final Duration loadTimeout;

  /// Ads fetched ahead of time go stale (Google: after an hour).
  final Duration adLifetime;

  /// How long to wait before trying again after nothing could be fetched.
  final Duration retryDelay;

  final DateTime Function() _clock;
  final ValueNotifier<bool> _privacyOptionsRequired = ValueNotifier(false);

  Future<void>? _ready;
  bool _readyDone = false;
  bool _sdkStarted = false;
  bool _consentAllowsAds = false;
  bool _consentKnown = false;
  bool _trackingAllowed = false;
  bool _fullScreenOpen = false;
  bool _disposed = false;

  final _Slot<SdkRewarded> _rewarded = _Slot();
  final _Slot<SdkInterstitial> _interstitial = _Slot();
  Timer? _rewardedRetry;
  Timer? _interstitialRetry;

  /// Completes when consent, the tracking prompt and SDK start-up are over
  /// (whether or not ads ended up allowed). Never throws.
  Future<void> get ready => _ready ??= _start();

  /// True once ads may be requested.
  bool get canLoadAds => _sdkStarted && _consentAllowsAds && !_disposed;

  /// True when only non-personalized ads may be requested.
  bool get nonPersonalized => !(_consentKnown && _trackingAllowed);

  @override
  ValueListenable<bool> get privacyOptionsRequired => _privacyOptionsRequired;

  @override
  Future<void> initialize() async {
    // Deliberately not awaited: a consent form can stay open for as long
    // as the player likes, and the game must start regardless.
    unawaited(ready);
  }

  Future<void> _start() async {
    try {
      _applyConsent(await sdk.gatherConsent());
      await _startSdkIfAllowed();
    } on Object catch (error) {
      debugPrint('[AdMobAdService] start-up failed, no ads: $error');
      _consentAllowsAds = false;
    } finally {
      _readyDone = true;
    }
  }

  void _applyConsent(ConsentOutcome consent) {
    _privacyOptionsRequired.value = consent.privacyOptionsRequired;
    _consentKnown = consent.canRequestAds;
    _consentAllowsAds =
        consent.canRequestAds ||
        (consent.checkFailed && adsIfConsentUnavailable);
  }

  Future<void> _startSdkIfAllowed() async {
    if (!_consentAllowsAds || _sdkStarted) return;
    _trackingAllowed = await sdk.requestTrackingPermission();
    await sdk.initialize(testDeviceIds: testDeviceIds);
    _sdkStarted = true;
    _preloadRewarded();
    _preloadInterstitial();
  }

  // ---- Rewarded video ------------------------------------------------------

  @override
  Future<RewardedAdResult> showRewarded(
    BuildContext context, {
    required String placement,
  }) async {
    if (_fullScreenOpen) return RewardedAdResult.unavailable;
    if (_readyDone && !canLoadAds) return RewardedAdResult.unavailable;
    _fullScreenOpen = true;
    try {
      var ad = _rewarded.take(_clock(), adLifetime, (old) => old.dispose());
      if (ad == null) {
        if (!context.mounted) return RewardedAdResult.unavailable;
        // Nothing was ready: fetch one now, with a small "Loading" notice
        // so the player is not left wondering.
        ad = await showDialog<SdkRewarded>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _LoadingAdDialog(load: _loadRewardedNow()),
        );
      }
      if (ad == null) return RewardedAdResult.unavailable;
      try {
        return await ad.show();
      } finally {
        ad.dispose();
      }
    } on Object catch (error) {
      debugPrint('[AdMobAdService] rewarded "$placement" failed: $error');
      return RewardedAdResult.unavailable;
    } finally {
      _fullScreenOpen = false;
      _preloadRewarded();
    }
  }

  Future<SdkRewarded?> _loadRewardedNow() async {
    await ready.timeout(loadTimeout, onTimeout: () {});
    if (!canLoadAds) return null;
    return _fetchRewarded();
  }

  Future<SdkRewarded?> _fetchRewarded() => _rewarded.fetch(
    () => sdk.loadRewarded(
      unitId: units.rewarded,
      nonPersonalized: nonPersonalized,
    ),
    timeout: loadTimeout,
    disposeLate: (ad) => ad.dispose(),
  );

  void _preloadRewarded({int attempt = 0}) {
    if (!canLoadAds || _rewarded.hasFresh(_clock(), adLifetime)) return;
    unawaited(
      _fetchRewarded().then((ad) {
        if (ad != null) {
          _rewarded.store(ad, _clock(), (old) => old.dispose());
        } else if (attempt < 2 && !_disposed) {
          _rewardedRetry?.cancel();
          _rewardedRetry = Timer(
            retryDelay,
            () => _preloadRewarded(attempt: attempt + 1),
          );
        }
      }),
    );
  }

  // ---- Full-screen ad between games ---------------------------------------

  @override
  Future<void> showInterstitial(
    BuildContext context, {
    required String placement,
  }) async {
    if (_fullScreenOpen || !canLoadAds) return;
    // Never make the player wait for one of these: show it only if it is
    // already here.
    final ad = _interstitial.take(_clock(), adLifetime, (old) => old.dispose());
    if (ad == null) {
      _preloadInterstitial();
      return;
    }
    _fullScreenOpen = true;
    try {
      await ad.show();
    } on Object catch (error) {
      debugPrint('[AdMobAdService] interstitial "$placement" failed: $error');
    } finally {
      ad.dispose();
      _fullScreenOpen = false;
      _preloadInterstitial();
    }
  }

  void _preloadInterstitial({int attempt = 0}) {
    if (!canLoadAds || _interstitial.hasFresh(_clock(), adLifetime)) return;
    unawaited(
      _interstitial
          .fetch(
            () => sdk.loadInterstitial(
              unitId: units.interstitial,
              nonPersonalized: nonPersonalized,
            ),
            timeout: loadTimeout,
            disposeLate: (ad) => ad.dispose(),
          )
          .then((ad) {
            if (ad != null) {
              _interstitial.store(ad, _clock(), (old) => old.dispose());
            } else if (attempt < 2 && !_disposed) {
              _interstitialRetry?.cancel();
              _interstitialRetry = Timer(
                retryDelay,
                () => _preloadInterstitial(attempt: attempt + 1),
              );
            }
          }),
    );
  }

  // ---- Banner --------------------------------------------------------------

  @override
  Widget buildBanner(BuildContext context, {required String placement}) =>
      _AdMobBanner(service: this);

  Future<SdkBanner?> _loadBanner(SdkBannerSize size) async {
    try {
      return await _withTimeout(
        sdk.loadBanner(
          unitId: units.banner,
          size: size,
          nonPersonalized: nonPersonalized,
        ),
        loadTimeout,
        (late) => late.dispose(),
      );
    } on Object catch (error) {
      debugPrint('[AdMobAdService] banner failed: $error');
      return null;
    }
  }

  // ---- Privacy -------------------------------------------------------------

  @override
  Future<void> showPrivacyOptions() async {
    try {
      _applyConsent(await sdk.showPrivacyOptions());
      await _startSdkIfAllowed();
      if (!canLoadAds) {
        _rewarded.clear((ad) => ad.dispose());
        _interstitial.clear((ad) => ad.dispose());
      }
    } on Object catch (error) {
      debugPrint('[AdMobAdService] privacy options failed: $error');
    }
  }

  /// Lets go of ads that were fetched ahead of time and stops retrying.
  void dispose() {
    _disposed = true;
    _rewardedRetry?.cancel();
    _interstitialRetry?.cancel();
    _rewarded.clear((ad) => ad.dispose());
    _interstitial.clear((ad) => ad.dispose());
  }
}

/// Completes with null if [future] takes longer than [timeout]. A result
/// that arrives after that is handed to [disposeLate] instead of leaking.
Future<T?> _withTimeout<T extends Object>(
  Future<T?> future,
  Duration timeout,
  void Function(T late) disposeLate,
) {
  final completer = Completer<T?>();
  final timer = Timer(timeout, () {
    if (!completer.isCompleted) completer.complete(null);
  });
  future.then(
    (value) {
      timer.cancel();
      if (!completer.isCompleted) {
        completer.complete(value);
      } else if (value != null) {
        disposeLate(value);
      }
    },
    onError: (Object error) {
      timer.cancel();
      debugPrint('[AdMobAdService] load failed: $error');
      if (!completer.isCompleted) completer.complete(null);
    },
  );
  return completer.future;
}

/// One ad fetched ahead of time, plus the fetch that may be under way.
class _Slot<T extends Object> {
  T? _ad;
  DateTime? _loadedAt;
  Future<T?>? _fetching;

  bool hasFresh(DateTime now, Duration lifetime) =>
      _fetching != null ||
      (_ad != null && now.difference(_loadedAt!) < lifetime);

  /// Hands over the stored ad if it is still fresh. A stale one is thrown
  /// away.
  T? take(DateTime now, Duration lifetime, void Function(T stale) dispose) {
    final ad = _ad;
    if (ad == null) return null;
    final fresh = now.difference(_loadedAt!) < lifetime;
    _ad = null;
    _loadedAt = null;
    if (fresh) return ad;
    dispose(ad);
    return null;
  }

  void store(T ad, DateTime now, void Function(T old) disposeOld) {
    final old = _ad;
    if (old != null) disposeOld(old);
    _ad = ad;
    _loadedAt = now;
  }

  /// Starts a fetch, or joins the one already running.
  Future<T?> fetch(
    Future<T?> Function() load, {
    required Duration timeout,
    required void Function(T late) disposeLate,
  }) {
    return _fetching ??= _withTimeout(
      Future.sync(load),
      timeout,
      disposeLate,
    ).whenComplete(() => _fetching = null);
  }

  void clear(void Function(T ad) dispose) {
    final ad = _ad;
    if (ad != null) dispose(ad);
    _ad = null;
    _loadedAt = null;
  }
}

/// "Loading video…" while a rewarded ad that was not ready is fetched. It
/// closes itself, handing back the ad (or null).
class _LoadingAdDialog extends StatefulWidget {
  const _LoadingAdDialog({required this.load});

  final Future<SdkRewarded?> load;

  @override
  State<_LoadingAdDialog> createState() => _LoadingAdDialogState();
}

class _LoadingAdDialogState extends State<_LoadingAdDialog> {
  @override
  void initState() {
    super.initState();
    widget.load.then(
      (ad) {
        if (mounted) {
          Navigator.of(context).pop(ad);
        } else {
          ad?.dispose();
        }
      },
      onError: (Object _) {
        if (mounted) Navigator.of(context).pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 18),
            Expanded(child: Text('Loading video…')),
          ],
        ),
      ),
    );
  }
}

class _AdMobBanner extends StatefulWidget {
  const _AdMobBanner({required this.service});

  final AdMobAdService service;

  @override
  State<_AdMobBanner> createState() => _AdMobBannerState();
}

class _AdMobBannerState extends State<_AdMobBanner> {
  double? _width;
  double _height = 0;
  BannerState _state = BannerState.loading;
  SdkBanner? _banner;

  /// Counts load attempts, so an old one can tell it has been replaced.
  int _attempt = 0;

  @override
  void dispose() {
    _attempt++;
    _banner?.dispose();
    super.dispose();
  }

  /// Reserves the strip for a screen [width] wide and starts loading.
  void _beginFor(double width) {
    _width = width;
    // A good first guess, so the strip is the right height (or within a
    // few pixels) before the SDK has answered.
    _height = BannerStrip.typicalHeight(width);
    _state = BannerState.loading;
    _banner?.dispose();
    _banner = null;
    unawaited(_load(width, ++_attempt));
  }

  Future<void> _load(double width, int attempt) async {
    final service = widget.service;
    bool stale() => !mounted || attempt != _attempt;

    await service.ready;
    if (stale()) return;
    if (!service.canLoadAds) return _fail();

    final size = await service.sdk.anchoredBannerSize(width.truncate());
    if (stale()) return;
    if (size == null) return _fail();
    setState(() => _height = size.height);

    final banner = await service._loadBanner(size);
    if (stale()) {
      banner?.dispose();
      return;
    }
    if (banner == null) return _fail();
    setState(() {
      _banner = banner;
      _state = BannerState.loaded;
    });
  }

  void _fail() => setState(() => _state = BannerState.failed);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width != _width) _beginFor(width);
        return BannerStrip(
          height: _height,
          state: _state,
          child: _banner?.view ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
