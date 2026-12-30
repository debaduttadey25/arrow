import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_services.dart';
import '../core/theme/game_theme.dart';
import '../models/app_settings.dart';
import 'providers.dart';

/// Owns user settings (sound, music, haptics, theme, premium customisation)
/// and applies side effects to the audio/haptics services.
class SettingsController extends Notifier<AppSettings> {
  late AppServices _services;

  @override
  AppSettings build() {
    _services = ref.watch(appServicesProvider);
    final loaded = _services.settingsRepository.load();
    _apply(loaded);
    return loaded;
  }

  void _apply(AppSettings settings) {
    _services.audio.setSfxEnabled(settings.soundEnabled);
    _services.audio.setMusicEnabled(settings.musicEnabled);
    _services.haptics.enabled = settings.hapticsEnabled;
  }

  void _commit(AppSettings next) {
    if (next == state) return;
    state = next;
    _apply(next);
    unawaited(_persist(next));
  }

  Future<void> _persist(AppSettings settings) async {
    try {
      await _services.settingsRepository.save(settings);
    } catch (error) {
      debugPrint('ArrowEscape: failed to save settings ($error)');
    }
  }

  void setSoundEnabled(bool enabled) => _commit(state.copyWith(soundEnabled: enabled));

  void setMusicEnabled(bool enabled) => _commit(state.copyWith(musicEnabled: enabled));

  void setHapticsEnabled(bool enabled) => _commit(state.copyWith(hapticsEnabled: enabled));

  void setNotificationsEnabled(bool enabled) => _commit(state.copyWith(notificationsEnabled: enabled));

  /// Selects a theme. Premium themes are refused for non-premium players.
  /// Returns true when the theme was applied.
  bool selectTheme(String themeId, {required bool isPremium}) {
    final theme = GameThemes.byId(themeId);
    if (theme.isPremium && !isPremium) return false;
    _commit(state.copyWith(themeId: theme.id));
    return true;
  }

  void setPremiumArrowEffects(bool enabled) => _commit(state.copyWith(premiumArrowEffects: enabled));

  void setPremiumGlossyArrows(bool enabled) => _commit(state.copyWith(premiumGlossyArrows: enabled));
}
