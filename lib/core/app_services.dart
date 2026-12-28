import '../repositories/level_repository.dart';
import '../repositories/progress_repository.dart';
import '../repositories/settings_repository.dart';
import '../services/ads/ad_frequency_policy.dart';
import '../services/ads/ads_service.dart';
import '../services/audio/audio_service.dart';
import '../services/billing/billing_service.dart';
import '../services/billing/purchase_verifier.dart';
import '../services/haptics/haptics_service.dart';
import '../services/storage/key_value_store.dart';
import 'app_config.dart';

/// Injectable time source (overridden in tests).
typedef Clock = DateTime Function();

/// Container for every long-lived service and repository. A single instance is
/// created during bootstrap and exposed through `appServicesProvider`.
class AppServices {
  AppServices({
    required this.progressRepository,
    required this.settingsRepository,
    required this.levelRepository,
    required this.audio,
    required this.haptics,
    required this.ads,
    required this.billing,
    required this.purchaseVerifier,
    required this.adFrequency,
    required this.cacheStore,
    required this.clock,
    required this.config,
  });

  final ProgressRepository progressRepository;
  final SettingsRepository settingsRepository;
  final LevelRepository levelRepository;
  final AudioService audio;
  final HapticsService haptics;
  final AdsService ads;
  final BillingService billing;
  final PurchaseVerifier purchaseVerifier;
  final AdFrequencyTracker adFrequency;

  /// Durable small values that are not player progress (entitlement cache).
  final KeyValueStore cacheStore;
  final Clock clock;
  final AppConfig config;
}
