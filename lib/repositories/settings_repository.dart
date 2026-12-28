import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../services/storage/key_value_store.dart';

/// Loads and saves app settings (SharedPreferences backed).
abstract interface class SettingsRepository {
  AppSettings load();

  Future<void> save(AppSettings settings);
}

class SharedPrefsSettingsRepository implements SettingsRepository {
  SharedPrefsSettingsRepository(this._store);

  final KeyValueStore _store;

  static const String storageKey = 'app_settings_v1';

  @override
  AppSettings load() {
    final raw = _store.getString(storageKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const AppSettings();
      return AppSettings.fromJson(decoded.cast<String, dynamic>());
    } catch (error) {
      debugPrint('ArrowEscape: could not read settings ($error); using defaults.');
      return const AppSettings();
    }
  }

  @override
  Future<void> save(AppSettings settings) =>
      _store.setString(storageKey, jsonEncode(settings.toJson()));
}
