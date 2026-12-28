import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_services.dart';
import '../core/theme/game_theme.dart';
import '../game_engine/daily_challenge.dart';
import '../game_engine/level_catalog.dart';
import '../models/app_settings.dart';
import '../models/player_progress.dart';
import 'entitlement_controller.dart';
import 'progress_controller.dart';
import 'settings_controller.dart';

/// Injected at startup with the real [AppServices] (tests override it with
/// fakes built on in-memory stores).
final appServicesProvider = Provider<AppServices>(
  (ref) => throw UnimplementedError('appServicesProvider must be overridden at startup'),
);

/// Campaign catalog loaded from `assets/levels/levels.json` during bootstrap.
final catalogProvider = Provider<LevelCatalog>(
  (ref) => throw UnimplementedError('catalogProvider must be overridden at startup'),
);

final progressProvider = NotifierProvider<ProgressController, PlayerProgress>(ProgressController.new);

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final entitlementProvider = NotifierProvider<EntitlementController, EntitlementState>(EntitlementController.new);

/// Whether the player has premium benefits right now.
///
/// Derived from the verified store entitlement; the cached entitlement only
/// applies as an offline grace period (handled inside the resolver).
final premiumActiveProvider = Provider<bool>((ref) {
  final services = ref.watch(appServicesProvider);
  final entitlement = ref.watch(entitlementProvider.select((s) => s.entitlement));
  return entitlement.isActiveAt(services.clock());
});

/// The visual theme the player is currently allowed to use.
final activeThemeProvider = Provider<GameTheme>((ref) {
  final settings = ref.watch(settingsProvider);
  final premium = ref.watch(premiumActiveProvider);
  return resolveActiveTheme(settings.themeId, isPremium: premium);
});

/// Today's daily challenge (deterministic for the current calendar day).
final dailyChallengeProvider = Provider<DailyChallenge>((ref) {
  final clock = ref.watch(appServicesProvider).clock;
  return DailyChallenge.forDate(clock());
});

/// Convenience accessors for one-off reads inside callbacks.
extension ProviderContainerX on WidgetRef {
  AppServices get services => read(appServicesProvider);

  LevelCatalog get catalog => read(catalogProvider);
}
