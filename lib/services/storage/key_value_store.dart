import 'dart:async';

import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal synchronous-read key/value abstraction over SharedPreferences
/// (settings) and Hive (save game, entitlement cache). Synchronous reads are
/// possible because boxes and preferences are opened during bootstrap before
/// the widget tree is built.
abstract interface class KeyValueStore {
  String? getString(String key);

  Future<void> setString(String key, String value);

  Future<void> remove(String key);

  Iterable<String> keys();
}

/// In-memory store used by tests and as a safe fallback.
class MemoryKeyValueStore implements KeyValueStore {
  MemoryKeyValueStore([Map<String, String>? initial]) : _data = {...?initial};

  final Map<String, String> _data;

  @override
  String? getString(String key) => _data[key];

  @override
  Future<void> setString(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _data.remove(key);
  }

  @override
  Iterable<String> keys() => _data.keys.toList(growable: false);
}

/// SharedPreferences backed store for simple settings.
class SharedPrefsKeyValueStore implements KeyValueStore {
  SharedPrefsKeyValueStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) async {
    final ok = await _prefs.setString(key, value);
    if (!ok) throw StateError('SharedPreferences failed to persist "$key"');
  }

  @override
  Future<void> remove(String key) => _prefs.remove(key);

  @override
  Iterable<String> keys() => _prefs.getKeys();
}

/// Hive backed store for the save game and entitlement cache.
class HiveKeyValueStore implements KeyValueStore {
  HiveKeyValueStore(this._box);

  final Box<dynamic> _box;

  @override
  String? getString(String key) {
    final value = _box.get(key);
    return value is String ? value : null;
  }

  @override
  Future<void> setString(String key, String value) => _box.put(key, value);

  @override
  Future<void> remove(String key) => _box.delete(key);

  @override
  Iterable<String> keys() => _box.keys.whereType<String>();
}
