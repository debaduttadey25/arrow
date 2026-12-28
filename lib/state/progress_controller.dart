import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_services.dart';
import '../features/rewards/reward_rules.dart';
import '../models/achievement.dart';
import '../models/level_record.dart';
import '../models/player_progress.dart';
import 'game_progress_gateway.dart';
import 'providers.dart';

/// Owns the save game. Every mutation updates [state] immediately, persists
/// asynchronously and keeps the wallet and statistics consistent.
class ProgressController extends Notifier<PlayerProgress> implements GameProgressGateway {
  late AppServices _services;

  @override
  PlayerProgress build() {
    _services = ref.watch(appServicesProvider);
    final loaded = _services.progressRepository.load();
    final normalized = RewardRules.refillHintsIfNeeded(loaded, _services.clock());
    if (!identical(normalized, loaded)) unawaited(_save(normalized));
    return normalized;
  }

  Future<void> _save(PlayerProgress progress) async {
    try {
      await _services.progressRepository.save(progress);
    } catch (error) {
      debugPrint('ArrowEscape: failed to save progress ($error)');
    }
  }

  void _commit(PlayerProgress next) {
    if (identical(next, state)) return;
    state = next;
    unawaited(_save(next));
  }

  // --- Entitlement / gameplay gateway ----------------------------------------

  @override
  bool get isPremium {
    final entitlement = ref.read(entitlementProvider).entitlement;
    return entitlement.isActiveAt(_services.clock());
  }

  @override
  bool consumeHint() {
    final premium = isPremium;
    if (!premium && state.hints <= 0) return false;
    _commit(RewardRules.consumeHint(state, premium: premium));
    return true;
  }

  @override
  void recordUndo() => _commit(state.copyWith(undosUsed: state.undosUsed + 1));

  @override
  void recordPlayStats({required int taps, required int seconds}) {
    if (taps <= 0 && seconds <= 0) return;
    _commit(state.copyWith(
      totalTaps: state.totalTaps + (taps > 0 ? taps : 0),
      totalPlaySeconds: state.totalPlaySeconds + (seconds > 0 ? seconds : 0),
    ));
  }

  // --- Campaign levels --------------------------------------------------------

  void markOnboardingDone() => _commit(state.copyWith(onboardingDone: true));

  void recordLevelStarted(int levelId) {
    final record = state.recordFor(levelId);
    _commit(state.copyWith(
      levels: {...state.levels, levelId: record.copyWith(playCount: record.playCount + 1)},
      levelsStarted: state.levelsStarted + 1,
      lastPlayedLevelId: levelId,
    ));
  }

  @override
  LevelRewardOutcome completeLevel({
    required int levelId,
    required int stars,
    required int moves,
    required int timeMs,
    required int arrowCount,
    required int difficulty,
  }) {
    final clampedStars = stars.clamp(0, 3);
    final record = state.recordFor(levelId);
    final first = !record.isCompleted;
    final coins = RewardRules.levelCoinReward(
      stars: clampedStars,
      arrowCount: arrowCount,
      difficulty: difficulty,
      firstCompletion: first,
    );
    final updatedRecord = record.withCompletion(stars: clampedStars, moves: moves, timeMs: timeMs);
    final next = state.copyWith(
      levels: {...state.levels, levelId: updatedRecord},
      coins: state.coins + coins,
      coinsEarnedTotal: state.coinsEarnedTotal + coins,
      lastPlayedLevelId: levelId,
    );
    _commit(next);
    return LevelRewardOutcome(
      progress: next,
      coinsAwarded: coins,
      stars: clampedStars,
      previousBestStars: record.stars,
      firstCompletion: first,
      newBestStars: clampedStars > record.stars,
      newBestTime: first || timeMs < record.bestTimeMs,
      totalStarsAfter: next.totalStars,
    );
  }

  // --- Daily challenge --------------------------------------------------------

  @override
  DailyRewardResult applyDailyResult({
    required String dateKey,
    required int stars,
    required int movesUsed,
    required int timeSeconds,
    required int baseCoins,
  }) {
    final reward = RewardRules.applyDailyChallengeResult(
      progress: state,
      dateKey: dateKey,
      stars: stars.clamp(0, 3),
      movesUsed: movesUsed,
      timeSeconds: timeSeconds,
      baseCoins: baseCoins,
    );
    _commit(reward.progress);
    return reward;
  }

  @override
  void recordDailyFailure(String dateKey) => _commit(RewardRules.recordDailyAttempt(state, dateKey));

  // --- Daily login ------------------------------------------------------------

  /// Claims today's login reward. Returns null if it was already claimed.
  LoginClaim? claimDailyLogin() {
    final now = _services.clock();
    if (!RewardRules.canClaimLoginReward(state, now)) return null;
    final claim = RewardRules.claimLoginReward(state, now);
    _commit(claim.progress);
    return claim;
  }

  // --- Economy ----------------------------------------------------------------

  bool spendCoins(int amount) {
    if (amount <= 0 || state.coins < amount) return false;
    _commit(state.copyWith(coins: state.coins - amount, coinsSpentTotal: state.coinsSpentTotal + amount));
    return true;
  }

  /// Converts coins into hints. Supports the single hint and 5-hint bundle.
  bool buyHintsWithCoins({required int quantity, required int totalCost}) {
    if (quantity <= 0 || totalCost < 0 || state.coins < totalCost) return false;
    _commit(state.copyWith(
      coins: state.coins - totalCost,
      coinsSpentTotal: state.coinsSpentTotal + totalCost,
      hints: state.hints + quantity,
      hintsPurchasedTotal: state.hintsPurchasedTotal + quantity,
    ));
    return true;
  }

  /// Grants the rewarded-video coin reward. Returns the amount granted.
  int grantRewardedCoins() {
    _commit(state.copyWith(
      coins: state.coins + RewardRules.rewardedCoins,
      coinsEarnedTotal: state.coinsEarnedTotal + RewardRules.rewardedCoins,
    ));
    return RewardRules.rewardedCoins;
  }

  /// Grants the rewarded-video hint reward. Returns the amount granted.
  int grantRewardedHints() {
    _commit(state.copyWith(
      hints: state.hints + RewardRules.rewardedHints,
      hintsPurchasedTotal: state.hintsPurchasedTotal + RewardRules.rewardedHints,
    ));
    return RewardRules.rewardedHints;
  }

  // --- Achievements -----------------------------------------------------------

  /// Claims a completed achievement's coin reward. Returns the coins granted
  /// (0 when it is not claimable).
  int claimAchievement(String id, {required bool isPremium}) {
    final statuses = Achievements.evaluate(state, isPremium: isPremium);
    AchievementStatus? match;
    for (final status in statuses) {
      if (status.definition.id == id) match = status;
    }
    if (match == null || !match.claimable) return 0;
    final reward = match.definition.rewardCoins;
    _commit(state.copyWith(
      coins: state.coins + reward,
      coinsEarnedTotal: state.coinsEarnedTotal + reward,
      claimedAchievements: {...state.claimedAchievements, id},
    ));
    return reward;
  }

  // --- Housekeeping -----------------------------------------------------------

  /// Tops up daily free hints when a new day starts while the app stays open.
  void syncDailyState() {
    final next = RewardRules.refillHintsIfNeeded(state, _services.clock());
    if (!identical(next, state)) _commit(next);
  }

  /// Wipes all progress (used from Settings after a confirmation dialog).
  void resetProgress() {
    final now = _services.clock();
    _commit(PlayerProgress(
      onboardingDone: true,
      hints: RewardRules.freeHintsPerDay,
      hintRefillKey: RewardRules.dateKey(now),
    ));
  }
}

/// Convenience: best record for a level (never null).
extension LevelRecordLookup on PlayerProgress {
  LevelRecord record(int levelId) => recordFor(levelId);
}
