import 'dart:convert';

import '../storage/key_value_store.dart';

/// Persisted ad frequency counters.
class AdFrequencyState {
  const AdFrequencyState({
    this.completionsSinceInterstitial = 0,
    this.lastInterstitialAt,
    this.interstitialsShown = 0,
    this.shownDayKey,
    this.interstitialsShownToday = 0,
  });

  final int completionsSinceInterstitial;
  final DateTime? lastInterstitialAt;
  final int interstitialsShown;
  final String? shownDayKey;
  final int interstitialsShownToday;

  AdFrequencyState copyWith({
    int? completionsSinceInterstitial,
    DateTime? lastInterstitialAt,
    int? interstitialsShown,
    String? shownDayKey,
    int? interstitialsShownToday,
  }) =>
      AdFrequencyState(
        completionsSinceInterstitial: completionsSinceInterstitial ?? this.completionsSinceInterstitial,
        lastInterstitialAt: lastInterstitialAt ?? this.lastInterstitialAt,
        interstitialsShown: interstitialsShown ?? this.interstitialsShown,
        shownDayKey: shownDayKey ?? this.shownDayKey,
        interstitialsShownToday: interstitialsShownToday ?? this.interstitialsShownToday,
      );

  Map<String, dynamic> toJson() => {
        'sinceLast': completionsSinceInterstitial,
        'lastAtMs': lastInterstitialAt?.millisecondsSinceEpoch,
        'shown': interstitialsShown,
        'day': shownDayKey,
        'shownToday': interstitialsShownToday,
      };

  factory AdFrequencyState.fromJson(Map<String, dynamic> json) => AdFrequencyState(
        completionsSinceInterstitial: json['sinceLast'] as int? ?? 0,
        lastInterstitialAt: json['lastAtMs'] is int
            ? DateTime.fromMillisecondsSinceEpoch(json['lastAtMs'] as int)
            : null,
        interstitialsShown: json['shown'] as int? ?? 0,
        shownDayKey: json['day'] as String?,
        interstitialsShownToday: json['shownToday'] as int? ?? 0,
      );
}

/// Decides when an interstitial may be shown after a campaign level.
///
/// Defaults: at most one interstitial every 3 completed levels, never within
/// 90 seconds of the previous one, never after level 1 (levelId < 2), and at
/// most 8 per calendar day. Premium members never see ads.
class AdFrequencyPolicy {
  const AdFrequencyPolicy({
    this.everyNCompletions = 3,
    this.minSecondsBetweenAds = 90,
    this.minLevelId = 2,
    this.maxPerDay = 8,
  });

  final int everyNCompletions;
  final int minSecondsBetweenAds;
  final int minLevelId;
  final int maxPerDay;

  static String _dayKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// Returns the state after counting one more campaign level completion.
  static AdFrequencyState recordCompletion(AdFrequencyState state, {required DateTime now}) =>
      state.copyWith(completionsSinceInterstitial: state.completionsSinceInterstitial + 1);

  /// Whether an interstitial is due right now, given the current counters.
  bool isDue(AdFrequencyState state, {required int levelId, required DateTime now, required bool isPremium}) {
    if (isPremium) return false;
    if (levelId < minLevelId) return false;
    if (state.completionsSinceInterstitial < everyNCompletions) return false;
    final last = state.lastInterstitialAt;
    if (last != null && now.difference(last) < Duration(seconds: minSecondsBetweenAds)) return false;
    final today = _dayKey(now);
    final shownToday = state.shownDayKey == today ? state.interstitialsShownToday : 0;
    if (shownToday >= maxPerDay) return false;
    return true;
  }

  /// Returns the state after an interstitial was actually displayed [now].
  static AdFrequencyState recordShown(AdFrequencyState state, {required DateTime now}) {
    final today = _dayKey(now);
    final shownToday = state.shownDayKey == today ? state.interstitialsShownToday : 0;
    return state.copyWith(
      completionsSinceInterstitial: 0,
      lastInterstitialAt: now,
      interstitialsShown: state.interstitialsShown + 1,
      shownDayKey: today,
      interstitialsShownToday: shownToday + 1,
    );
  }
}

/// Persists [AdFrequencyState] in a [KeyValueStore] and exposes atomic
/// count/check/record operations.
class AdFrequencyTracker {
  AdFrequencyTracker(this._store, {this.policy = const AdFrequencyPolicy()});

  final KeyValueStore _store;
  final AdFrequencyPolicy policy;

  static const String storageKey = 'ad_frequency_v1';

  AdFrequencyState get state {
    final raw = _store.getString(storageKey);
    if (raw == null) return const AdFrequencyState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return AdFrequencyState.fromJson(decoded.cast<String, dynamic>());
    } catch (_) {
      // Corrupt counter: start over rather than blocking the game.
    }
    return const AdFrequencyState();
  }

  Future<void> _persist(AdFrequencyState next) => _store.setString(storageKey, jsonEncode(next.toJson()));

  /// Counts one campaign completion. Returns the updated state.
  Future<AdFrequencyState> countCompletion(DateTime now) async {
    final next = AdFrequencyPolicy.recordCompletion(state, now: now);
    await _persist(next);
    return next;
  }

  /// Counts a completion and reports whether an interstitial should be shown
  /// when the player leaves the result screen.
  Future<bool> shouldShowAfterCompletion({
    required int levelId,
    required DateTime now,
    required bool isPremium,
  }) async {
    final counted = await countCompletion(now);
    return policy.isDue(counted, levelId: levelId, now: now, isPremium: isPremium);
  }

  /// Records that an interstitial was displayed.
  Future<void> recordInterstitialShown(DateTime now) => _persist(AdFrequencyPolicy.recordShown(state, now: now));
}
