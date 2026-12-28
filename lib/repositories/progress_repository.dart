import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/player_progress.dart';
import '../services/storage/key_value_store.dart';

/// Loads and saves the player's progress document.
abstract interface class ProgressRepository {
  /// Synchronous so the first frame already has the real save data.
  PlayerProgress load();

  Future<void> save(PlayerProgress progress);
}

/// Stores the save as a JSON document inside Hive (via [KeyValueStore]).
///
/// If the document is corrupt or from an incompatible future format, the bad
/// payload is quarantined under a backup key and a fresh save is returned so
/// the player is never locked out of the game.
class LocalProgressRepository implements ProgressRepository {
  LocalProgressRepository(this._store);

  final KeyValueStore _store;

  static const String storageKey = 'player_progress';
  static const String corruptBackupPrefix = 'player_progress_corrupt_';

  @override
  PlayerProgress load() {
    final raw = _store.getString(storageKey);
    if (raw == null || raw.isEmpty) return const PlayerProgress();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Progress root is not an object');
      }
      return PlayerProgress.fromJson(decoded.cast<String, dynamic>());
    } catch (error) {
      debugPrint('ArrowEscape: could not read save ($error); starting fresh and keeping a backup.');
      // Quarantine the unreadable payload without blocking startup.
      _store.setString('$corruptBackupPrefix${DateTime.now().millisecondsSinceEpoch}', raw).catchError((_) {});
      return const PlayerProgress();
    }
  }

  @override
  Future<void> save(PlayerProgress progress) =>
      _store.setString(storageKey, jsonEncode(progress.toJson()));
}
