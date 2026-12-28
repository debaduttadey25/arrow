import 'package:meta/meta.dart';

import 'daily_result.dart';
import 'level_record.dart';

const Object _unset = Object();

/// Complete local save game. Immutable value object serialised as JSON into
/// Hive by the progress repository.
@immutable
class PlayerProgress {
  const PlayerProgress({
    this.coins = 0,
    this.hints = 3,
    this.levels = const {},
    this.dailyResults = const {},
    this.claimedAchievements = const {},
    this.coinsEarnedTotal = 0,
    this.coinsSpentTotal = 0,
    this.hintsUsedTotal = 0,
    this.hintsPurchasedTotal = 0,
    this.undosUsed = 0,
    this.totalTaps = 0,
    this.totalPlaySeconds = 0,
    this.levelsStarted = 0,
    this.dailyStreak = 0,
    this.bestDailyStreak = 0,
    this.lastDailyCompletedKey,
    this.loginCycleDay = 0,
    this.lastLoginRewardKey,
    this.hintRefillKey,
    this.lastPlayedLevelId,
    this.fastestDailySeconds = 0,
    this.onboardingDone = false,
  });

  static const int currentSchemaVersion = 1;

  // --- Wallet ---------------------------------------------------------------
  final int coins;
  final int hints;

  // --- Campaign -------------------------------------------------------------
  final Map<int, LevelRecord> levels;
  final int? lastPlayedLevelId;

  // --- Daily challenge ------------------------------------------------------
  /// dateKey -> best result.
  final Map<String, DailyResult> dailyResults;
  final int dailyStreak;
  final int bestDailyStreak;
  final String? lastDailyCompletedKey;
  final int fastestDailySeconds;

  // --- Daily login reward ---------------------------------------------------
  /// Last cycle day claimed (1..7), 0 when never claimed.
  final int loginCycleDay;
  final String? lastLoginRewardKey;

  // --- Hints ----------------------------------------------------------------
  final String? hintRefillKey;

  // --- Statistics -----------------------------------------------------------
  final int coinsEarnedTotal;
  final int coinsSpentTotal;
  final int hintsUsedTotal;
  final int hintsPurchasedTotal;
  final int undosUsed;
  final int totalTaps;
  final int totalPlaySeconds;
  final int levelsStarted;

  // --- Achievements ---------------------------------------------------------
  final Set<String> claimedAchievements;

  // --- Misc -----------------------------------------------------------------
  final bool onboardingDone;

  // --- Derived getters --------------------------------------------------------
  int get levelsCompleted => levels.values.where((r) => r.isCompleted).length;

  int get totalStars => levels.values.fold(0, (sum, r) => sum + r.stars);

  int get perfectLevels => levels.values.where((r) => r.stars >= 3).length;

  int get dailyChallengesCompleted => dailyResults.values.where((r) => r.completed).length;

  LevelRecord recordFor(int levelId) => levels[levelId] ?? const LevelRecord();

  DailyResult? dailyFor(String dateKey) => dailyResults[dateKey];

  bool isDailyCompleted(String dateKey) => dailyResults[dateKey]?.completed ?? false;

  PlayerProgress copyWith({
    int? coins,
    int? hints,
    Map<int, LevelRecord>? levels,
    Map<String, DailyResult>? dailyResults,
    Set<String>? claimedAchievements,
    int? coinsEarnedTotal,
    int? coinsSpentTotal,
    int? hintsUsedTotal,
    int? hintsPurchasedTotal,
    int? undosUsed,
    int? totalTaps,
    int? totalPlaySeconds,
    int? levelsStarted,
    int? dailyStreak,
    int? bestDailyStreak,
    Object? lastDailyCompletedKey = _unset,
    int? loginCycleDay,
    Object? lastLoginRewardKey = _unset,
    Object? hintRefillKey = _unset,
    Object? lastPlayedLevelId = _unset,
    int? fastestDailySeconds,
    bool? onboardingDone,
  }) =>
      PlayerProgress(
        coins: coins ?? this.coins,
        hints: hints ?? this.hints,
        levels: levels ?? this.levels,
        dailyResults: dailyResults ?? this.dailyResults,
        claimedAchievements: claimedAchievements ?? this.claimedAchievements,
        coinsEarnedTotal: coinsEarnedTotal ?? this.coinsEarnedTotal,
        coinsSpentTotal: coinsSpentTotal ?? this.coinsSpentTotal,
        hintsUsedTotal: hintsUsedTotal ?? this.hintsUsedTotal,
        hintsPurchasedTotal: hintsPurchasedTotal ?? this.hintsPurchasedTotal,
        undosUsed: undosUsed ?? this.undosUsed,
        totalTaps: totalTaps ?? this.totalTaps,
        totalPlaySeconds: totalPlaySeconds ?? this.totalPlaySeconds,
        levelsStarted: levelsStarted ?? this.levelsStarted,
        dailyStreak: dailyStreak ?? this.dailyStreak,
        bestDailyStreak: bestDailyStreak ?? this.bestDailyStreak,
        lastDailyCompletedKey: identical(lastDailyCompletedKey, _unset)
            ? this.lastDailyCompletedKey
            : lastDailyCompletedKey as String?,
        loginCycleDay: loginCycleDay ?? this.loginCycleDay,
        lastLoginRewardKey: identical(lastLoginRewardKey, _unset)
            ? this.lastLoginRewardKey
            : lastLoginRewardKey as String?,
        hintRefillKey: identical(hintRefillKey, _unset) ? this.hintRefillKey : hintRefillKey as String?,
        lastPlayedLevelId: identical(lastPlayedLevelId, _unset)
            ? this.lastPlayedLevelId
            : lastPlayedLevelId as int?,
        fastestDailySeconds: fastestDailySeconds ?? this.fastestDailySeconds,
        onboardingDone: onboardingDone ?? this.onboardingDone,
      );

  Map<String, dynamic> toJson() => {
        'v': currentSchemaVersion,
        'coins': coins,
        'hints': hints,
        'levels': {for (final e in levels.entries) e.key.toString(): e.value.toJson()},
        'daily': {for (final e in dailyResults.entries) e.key: e.value.toJson()},
        'claimedAchievements': claimedAchievements.toList()..sort(),
        'coinsEarnedTotal': coinsEarnedTotal,
        'coinsSpentTotal': coinsSpentTotal,
        'hintsUsedTotal': hintsUsedTotal,
        'hintsPurchasedTotal': hintsPurchasedTotal,
        'undosUsed': undosUsed,
        'totalTaps': totalTaps,
        'totalPlaySeconds': totalPlaySeconds,
        'levelsStarted': levelsStarted,
        'dailyStreak': dailyStreak,
        'bestDailyStreak': bestDailyStreak,
        'lastDailyCompletedKey': lastDailyCompletedKey,
        'loginCycleDay': loginCycleDay,
        'lastLoginRewardKey': lastLoginRewardKey,
        'hintRefillKey': hintRefillKey,
        'lastPlayedLevelId': lastPlayedLevelId,
        'fastestDailySeconds': fastestDailySeconds,
        'onboardingDone': onboardingDone,
      };

  static PlayerProgress fromJson(Map<String, dynamic> json) {
    final version = json['v'] as int? ?? 1;
    if (version > currentSchemaVersion) {
      // A newer build wrote this save. Load the compatible prefix rather than
      // crashing; unknown fields are ignored.
    }
    final rawLevels = (json['levels'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawDaily = (json['daily'] as Map?)?.cast<String, dynamic>() ?? const {};
    return PlayerProgress(
      coins: _asInt(json['coins']),
      hints: _asInt(json['hints'], fallback: 3),
      levels: {
        for (final e in rawLevels.entries)
          if (int.tryParse(e.key) != null)
            int.parse(e.key): LevelRecord.fromJson((e.value as Map).cast<String, dynamic>()),
      },
      dailyResults: {
        for (final e in rawDaily.entries) e.key: DailyResult.fromJson((e.value as Map).cast<String, dynamic>()),
      },
      claimedAchievements: {...((json['claimedAchievements'] as List?)?.cast<String>() ?? const <String>[])},
      coinsEarnedTotal: _asInt(json['coinsEarnedTotal']),
      coinsSpentTotal: _asInt(json['coinsSpentTotal']),
      hintsUsedTotal: _asInt(json['hintsUsedTotal']),
      hintsPurchasedTotal: _asInt(json['hintsPurchasedTotal']),
      undosUsed: _asInt(json['undosUsed']),
      totalTaps: _asInt(json['totalTaps']),
      totalPlaySeconds: _asInt(json['totalPlaySeconds']),
      levelsStarted: _asInt(json['levelsStarted']),
      dailyStreak: _asInt(json['dailyStreak']),
      bestDailyStreak: _asInt(json['bestDailyStreak']),
      lastDailyCompletedKey: json['lastDailyCompletedKey'] as String?,
      loginCycleDay: _asInt(json['loginCycleDay']),
      lastLoginRewardKey: json['lastLoginRewardKey'] as String?,
      hintRefillKey: json['hintRefillKey'] as String?,
      lastPlayedLevelId: json['lastPlayedLevelId'] as int?,
      fastestDailySeconds: _asInt(json['fastestDailySeconds']),
      onboardingDone: json['onboardingDone'] as bool? ?? false,
    );
  }

  static int _asInt(Object? value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }
}
