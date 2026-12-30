import 'package:flutter/widgets.dart';

/// Master switch for all advertising. Set to `true` to bring back the AdMob
/// banners, interstitials and rewarded-video buttons.
const bool adsEnabled = false;

/// AdMob unit configuration.
///
/// By default (and whenever `ADMOB_USE_TEST_ADS` is not `false`) Google's
/// official sample unit ids are used so development builds never generate
/// invalid traffic. Release builds pass real ids via `--dart-define`:
///
/// ```
/// flutter build appbundle --release \
///   --dart-define=ADMOB_USE_TEST_ADS=false \
///   --dart-define=ADMOB_BANNER_ID=ca-app-pub-.../... \
///   --dart-define=ADMOB_INTERSTITIAL_ID=ca-app-pub-.../... \
///   --dart-define=ADMOB_REWARDED_ID=ca-app-pub-.../...
/// ```
class AdConfig {
  const AdConfig({
    required this.bannerUnitId,
    required this.interstitialUnitId,
    required this.rewardedUnitId,
    required this.testMode,
  });

  final String bannerUnitId;
  final String interstitialUnitId;
  final String rewardedUnitId;

  /// True when sample ad units are in use.
  final bool testMode;

  static const String testBannerUnitId = 'ca-app-pub-3940256099942544/9214589741';
  static const String testInterstitialUnitId = 'ca-app-pub-3940256099942544/1033173712';
  static const String testRewardedUnitId = 'ca-app-pub-3940256099942544/5224354917';
  static const String testAppId = 'ca-app-pub-3940256099942544~3347511713';

  static const bool _useTestAds = bool.fromEnvironment('ADMOB_USE_TEST_ADS', defaultValue: true);
  static const String _banner = String.fromEnvironment('ADMOB_BANNER_ID');
  static const String _interstitial = String.fromEnvironment('ADMOB_INTERSTITIAL_ID');
  static const String _rewarded = String.fromEnvironment('ADMOB_REWARDED_ID');

  /// Resolves the configuration for the current build flavour.
  factory AdConfig.fromEnvironment() => AdConfig(
        testMode: _useTestAds || _banner.isEmpty || _interstitial.isEmpty || _rewarded.isEmpty,
        bannerUnitId: _useTestAds || _banner.isEmpty ? testBannerUnitId : _banner,
        interstitialUnitId: _useTestAds || _interstitial.isEmpty ? testInterstitialUnitId : _interstitial,
        rewardedUnitId: _useTestAds || _rewarded.isEmpty ? testRewardedUnitId : _rewarded,
      );
}

/// Outcome of attempting to show an interstitial.
enum InterstitialResult { shown, notReady, failed }

/// Outcome of a rewarded video session.
enum RewardedAdResult {
  /// The user watched long enough and earned the reward.
  rewarded,

  /// The user closed the ad early; no reward.
  dismissed,

  /// No ad was loaded. The service starts loading another one.
  notReady,

  /// Rewarded ads are unavailable (no consent, not initialised, unsupported).
  unavailable,

  /// The ad failed to show.
  failed,
}

/// Advertising service used by the rest of the app.
abstract interface class AdsService {
  /// Loads consent info, shows the consent form when required and initialises
  /// the ads SDK. Never throws; failures leave ads disabled gracefully.
  Future<void> initialize();

  /// Whether the SDK finished initialising.
  bool get isInitialized;

  /// Whether consent allows requesting ads right now.
  bool get canRequestAds;

  /// Whether a UMP privacy options entry point must be shown in settings.
  Future<bool> isPrivacyOptionsRequired();

  /// Opens the UMP privacy options form (re-consent / opt out of personalised ads).
  Future<void> showPrivacyOptions();

  /// Shows a preloaded interstitial, completing when it is dismissed.
  Future<InterstitialResult> showInterstitial();

  /// Shows a preloaded rewarded video.
  Future<RewardedAdResult> showRewarded();

  /// Returns a banner widget for non-gameplay screens, or an empty box when
  /// ads cannot be requested.
  Widget buildBanner();

  /// Whether an interstitial is currently loaded.
  bool get isInterstitialReady;

  /// Whether a rewarded ad is currently loaded.
  bool get isRewardedReady;

  Future<void> dispose();
}

/// Ads-free implementation used in tests and unsupported platforms.
class NoopAdsService implements AdsService {
  int interstitialRequests = 0;
  int rewardedRequests = 0;

  @override
  bool get isInitialized => false;

  @override
  bool get canRequestAds => false;

  @override
  bool get isInterstitialReady => false;

  @override
  bool get isRewardedReady => false;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> isPrivacyOptionsRequired() async => false;

  @override
  Future<void> showPrivacyOptions() async {}

  @override
  Future<InterstitialResult> showInterstitial() async {
    interstitialRequests++;
    return InterstitialResult.notReady;
  }

  @override
  Future<RewardedAdResult> showRewarded() async {
    rewardedRequests++;
    return RewardedAdResult.unavailable;
  }

  @override
  Widget buildBanner() => const SizedBox.shrink();

  @override
  Future<void> dispose() async {}
}
