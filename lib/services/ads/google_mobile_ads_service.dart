import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads_service.dart';

/// Real Google AdMob implementation with Google User Messaging Platform (UMP)
/// consent handling.
///
/// Startup flow (see [initialize]):
/// 1. `ConsentInformation.requestConsentInfoUpdate`
/// 2. `ConsentForm.loadAndShowConsentFormIfRequired` (form appears only where
///    GDPR/consent rules require it)
/// 3. `ConsentInformation.canRequestAds` gates the SDK initialisation
/// 4. `MobileAds.initialize` and preloading of interstitial + rewarded ads
class GoogleMobileAdsService implements AdsService {
  GoogleMobileAdsService({AdConfig? config}) : config = config ?? AdConfig.fromEnvironment();

  final AdConfig config;

  Future<void>? _initializing;
  bool _sdkInitialized = false;
  bool _canRequestAds = false;
  bool _disposed = false;

  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;

  String? _lastInterstitialError;
  String? _lastRewardedError;

  /// Diagnostics for troubleshooting in debug builds.
  String? get lastInterstitialError => _lastInterstitialError;
  String? get lastRewardedError => _lastRewardedError;

  @override
  bool get isInitialized => _sdkInitialized;

  @override
  bool get canRequestAds => _canRequestAds;

  @override
  bool get isInterstitialReady => _interstitial != null;

  @override
  bool get isRewardedReady => _rewarded != null;

  @override
  Future<void> initialize() {
    return _initializing ??= _initializeInternal();
  }

  Future<void> _initializeInternal() async {
    try {
      final consentUpdated = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () async {
          try {
            await ConsentForm.loadAndShowConsentFormIfRequired((FormError? error) {
              if (error != null) {
                debugPrint('ArrowEscape: consent form error ${error.errorCode}: ${error.message}');
              }
            });
            _canRequestAds = await ConsentInformation.instance.canRequestAds();
            if (_canRequestAds) await _initializeSdk();
          } catch (error) {
            debugPrint('ArrowEscape: consent flow failed ($error)');
          } finally {
            if (!consentUpdated.isCompleted) consentUpdated.complete();
          }
        },
        (FormError error) async {
          debugPrint('ArrowEscape: consent info update failed ${error.errorCode}: ${error.message}');
          try {
            // Without fresh consent info, only continue if the SDK already has
            // consent from a previous session.
            _canRequestAds = await ConsentInformation.instance.canRequestAds();
            if (_canRequestAds) await _initializeSdk();
          } catch (_) {}
          if (!consentUpdated.isCompleted) consentUpdated.complete();
        },
      );
      await consentUpdated.future.timeout(const Duration(seconds: 15), onTimeout: () {
        debugPrint('ArrowEscape: consent update timed out; ads stay off for now.');
      });
    } catch (error) {
      debugPrint('ArrowEscape: ads initialisation failed ($error)');
    }
  }

  Future<void> _initializeSdk() async {
    if (_sdkInitialized || _disposed) return;
    try {
      await MobileAds.instance.initialize();
      _sdkInitialized = true;
      _loadInterstitial();
      _loadRewarded();
    } catch (error) {
      debugPrint('ArrowEscape: MobileAds.initialize failed ($error)');
    }
  }

  void _loadInterstitial() {
    if (_disposed || !_sdkInitialized || !_canRequestAds || _interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: config.interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingInterstitial = false;
          if (_disposed) {
            ad.dispose();
            return;
          }
          _interstitial = ad;
          _lastInterstitialError = null;
        },
        onAdFailedToLoad: (error) {
          _loadingInterstitial = false;
          _lastInterstitialError = '${error.code}: ${error.message}';
          debugPrint('ArrowEscape: interstitial failed to load (${error.code}: ${error.message})');
        },
      ),
    );
  }

  void _loadRewarded() {
    if (_disposed || !_sdkInitialized || !_canRequestAds || _rewarded != null || _loadingRewarded) return;
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: config.rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingRewarded = false;
          if (_disposed) {
            ad.dispose();
            return;
          }
          _rewarded = ad;
          _lastRewardedError = null;
        },
        onAdFailedToLoad: (error) {
          _loadingRewarded = false;
          _lastRewardedError = '${error.code}: ${error.message}';
          debugPrint('ArrowEscape: rewarded ad failed to load (${error.code}: ${error.message})');
        },
      ),
    );
  }

  @override
  Future<bool> isPrivacyOptionsRequired() async {
    try {
      final status = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
      return status == PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> showPrivacyOptions() async {
    try {
      await ConsentForm.showPrivacyOptionsForm((FormError? error) {
        if (error != null) {
          debugPrint('ArrowEscape: privacy options form error ${error.errorCode}: ${error.message}');
        }
      });
      _canRequestAds = await ConsentInformation.instance.canRequestAds();
      if (_canRequestAds && !_sdkInitialized) {
        await _initializeSdk();
      }
    } catch (error) {
      debugPrint('ArrowEscape: could not open privacy options ($error)');
    }
  }

  @override
  Future<InterstitialResult> showInterstitial() async {
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return InterstitialResult.notReady;
    }
    _interstitial = null;
    final result = Completer<InterstitialResult>();
    void finish(InterstitialResult value) {
      if (!result.isCompleted) result.complete(value);
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
        finish(InterstitialResult.shown);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('ArrowEscape: interstitial failed to show (${error.code}: ${error.message})');
        ad.dispose();
        _loadInterstitial();
        finish(InterstitialResult.failed);
      },
    );
    try {
      await ad.show();
    } catch (error) {
      debugPrint('ArrowEscape: interstitial show threw ($error)');
      ad.dispose();
      _loadInterstitial();
      return InterstitialResult.failed;
    }
    // If the dismiss callback is ever lost, do not leave navigation hanging.
    return result.future.timeout(const Duration(seconds: 45), onTimeout: () {
      _loadInterstitial();
      return InterstitialResult.shown;
    });
  }

  @override
  Future<RewardedAdResult> showRewarded() async {
    if (!_sdkInitialized || !_canRequestAds) return RewardedAdResult.unavailable;
    final ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return RewardedAdResult.notReady;
    }
    _rewarded = null;
    var earned = false;
    final result = Completer<RewardedAdResult>();
    void finish(RewardedAdResult value) {
      if (!result.isCompleted) result.complete(value);
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadRewarded();
        finish(earned ? RewardedAdResult.rewarded : RewardedAdResult.dismissed);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('ArrowEscape: rewarded failed to show (${error.code}: ${error.message})');
        ad.dispose();
        _loadRewarded();
        finish(RewardedAdResult.failed);
      },
    );
    try {
      await ad.show(onUserEarnedReward: (ad, reward) {
        earned = true;
      });
    } catch (error) {
      debugPrint('ArrowEscape: rewarded show threw ($error)');
      ad.dispose();
      _loadRewarded();
      return RewardedAdResult.failed;
    }
    return result.future.timeout(const Duration(seconds: 95), onTimeout: () {
      _loadRewarded();
      return earned ? RewardedAdResult.rewarded : RewardedAdResult.dismissed;
    });
  }

  @override
  Widget buildBanner() {
    if (!_sdkInitialized || !_canRequestAds) return const SizedBox.shrink();
    return _AdaptiveBanner(adUnitId: config.bannerUnitId);
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _interstitial?.dispose();
    _interstitial = null;
    _rewarded?.dispose();
    _rewarded = null;
  }
}

/// Anchored adaptive banner that collapses to zero height until loaded and
/// disposes itself with the widget tree (important for low-memory devices).
class _AdaptiveBanner extends StatefulWidget {
  const _AdaptiveBanner({required this.adUnitId});

  final String adUnitId;

  @override
  State<_AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends State<_AdaptiveBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  bool _requested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requested) {
      _requested = true;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final width = MediaQuery.sizeOf(context).width.truncate();
      final orientation = MediaQuery.orientationOf(context);
      final adaptiveSize = await AdSize.getLargeAnchoredAdaptiveBannerAdSizeWithOrientation(orientation, width);
      if (!mounted) return;
      final ad = BannerAd(
        adUnitId: widget.adUnitId,
        size: adaptiveSize ?? AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!mounted) {
              ad.dispose();
              return;
            }
            setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, error) {
            debugPrint('ArrowEscape: banner failed to load (${error.code}: ${error.message})');
            ad.dispose();
            if (mounted) setState(() => _ad = null);
          },
        ),
      );
      _ad = ad;
      await ad.load();
    } catch (error) {
      debugPrint('ArrowEscape: banner load error ($error)');
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    _ad = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
