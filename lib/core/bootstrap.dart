import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game_engine/level_catalog.dart';
import '../repositories/level_repository.dart';
import '../repositories/progress_repository.dart';
import '../repositories/settings_repository.dart';
import '../services/ads/ad_frequency_policy.dart';
import '../services/ads/ads_service.dart';
import '../services/ads/google_mobile_ads_service.dart';
import '../services/audio/audio_service.dart';
import '../services/billing/play_billing_service.dart';
import '../services/billing/purchase_verifier.dart';
import '../services/haptics/haptics_service.dart';
import '../services/storage/key_value_store.dart';
import 'app_config.dart';
import 'app_services.dart';

/// Everything the widget tree needs at startup.
class BootstrapResult {
  const BootstrapResult({required this.services, required this.catalog});

  final AppServices services;
  final LevelCatalog catalog;
}

/// Opens storage, loads the shipped level catalog and assembles the real
/// service implementations. Runs before `runApp` so the first frame already
/// has the player's real save data.
Future<BootstrapResult> bootstrapApp() async {
  final config = AppConfig.fromEnvironment;

  // Settings live in SharedPreferences; save game + caches live in Hive.
  final prefs = await SharedPreferences.getInstance();
  final settingsStore = SharedPrefsKeyValueStore(prefs);

  await Hive.initFlutter('arrow_escape');
  final box = await Hive.openBox<dynamic>('arrow_escape_kv');
  final hiveStore = HiveKeyValueStore(box);

  final levelRepository = const AssetLevelRepository();
  LevelCatalog catalog;
  try {
    catalog = await levelRepository.load();
  } catch (error, stack) {
    // The catalog is a bundled asset; if it is ever unreadable the app still
    // boots into a safe empty state instead of crashing on launch.
    debugPrint('ArrowEscape: level catalog failed to load ($error)\n$stack');
    catalog = LevelCatalog(const []);
  }

  final PurchaseVerifier verifier = _buildVerifier(config);
  final audio = AudioPlayersService();
  // Ads are switched off for now; see [adsEnabled].
  final AdsService ads = adsEnabled ? GoogleMobileAdsService(config: AdConfig.fromEnvironment()) : NoopAdsService();

  final services = AppServices(
    progressRepository: LocalProgressRepository(hiveStore),
    settingsRepository: SharedPrefsSettingsRepository(settingsStore),
    levelRepository: levelRepository,
    audio: audio,
    haptics: HapticsService(),
    ads: ads,
    billing: PlayBillingService(),
    purchaseVerifier: verifier,
    adFrequency: AdFrequencyTracker(hiveStore),
    cacheStore: hiveStore,
    clock: DateTime.now,
    config: config,
  );

  // Start audio and the ads/consent flow in the background; the UI never
  // blocks on either of them.
  unawaited(audio.init());
  unawaited(ads.initialize());

  return BootstrapResult(services: services, catalog: catalog);
}

PurchaseVerifier _buildVerifier(AppConfig config) {
  const base = PlayStorePurchaseVerifier();
  if (!config.serverVerificationEnabled) return base;
  final uri = Uri.tryParse(config.verifyUrl.trim());
  if (uri == null || !uri.hasScheme) {
    debugPrint('ArrowEscape: VERIFY_URL is not a valid URL; using Play Store verification only.');
    return base;
  }
  return RemotePurchaseVerifier(endpoint: uri, fallback: base);
}
