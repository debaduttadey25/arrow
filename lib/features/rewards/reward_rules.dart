import '../../models/daily_result.dart';
import '../../models/player_progress.dart';

/// A single day in the 7-day daily login cycle.
class LoginReward {
  const LoginReward({required this.day, this.coins = 0, this.hints = 0});

  final int day;
  final int coins;
  final int hints;

  bool get isBigReward => day == 7;

  String get label {
    if (coins > 0 && hints > 0) return '$coins coins + $hints hints';
    if (coins > 0) return '$coins coins';
    return '$hints hint${hints == 1 ? '' : 's'}';
  }
}

/// The result of claiming a daily login reward.
class LoginClaim {
  const LoginClaim({required this.progress, required this.reward, required this.cycleDay});
  final PlayerProgress progress;
  final LoginReward reward;

  /// Cycle day (1..7) that was claimed.
  final int cycleDay;
}

/// The result of completing a campaign level.
class LevelRewardOutcome {
  const LevelRewardOutcome({
    required this.progress,
    required this.coinsAwarded,
    required this.stars,
    required this.previousBestStars,
    required this.firstCompletion,
    required this.newBestStars,
    required this.newBestTime,
    required this.totalStarsAfter,
  });

  final PlayerProgress progress;
  final int coinsAwarded;
  final int stars;

  /// Best stars before this run.
  final int previousBestStars;

  /// True when this was the first ever completion of the level.
  final bool firstCompletion;
  final bool newBestStars;
  final bool newBestTime;
  final int totalStarsAfter;
}

/// The result of completing a daily challenge for the first time on a day.
class DailyRewardResult {
  const DailyRewardResult({
    required this.progress,
    required this.coinsAwarded,
    required this.baseCoins,
    required this.streakBonus,
    required this.newStreak,
    required this.alreadyRewarded,
  });

  final PlayerProgress progress;
  final int coinsAwarded;
  final int baseCoins;
  final int streakBonus;
  final int newStreak;

  /// True when today's challenge had already been completed before.
  final bool alreadyRewarded;
}

/// Pure reward and economy rules. Kept free of Flutter so they are unit
/// testable and so UI and persistence can never disagree about payouts.
abstract final class RewardRules {
  /// Free hint refill per day (the wallet is topped up to this amount once a
  /// day). Premium members have unlimited hints and ignore this.
  static const int freeHintsPerDay = 3;

  /// Coins for buying a single hint in the shop.
  static const int hintPriceCoins = 60;

  /// Coins for a 5-hint bundle in the shop (16% saving).
  static const int hintBundleSize = 5;
  static const int hintBundlePriceCoins = 250;

  /// Coins for the in-game "+3 moves" continue after a daily challenge fail.
  static const int continueMoveCostCoins = 50;
  static const int continueMoveBonus = 3;

  /// Coins granted for watching a rewarded video (choose in shop).
  static const int rewardedCoins = 100;
  static const int rewardedHints = 2;

  /// The 7 day login reward cycle.
  static const List<LoginReward> loginCycle = [
    LoginReward(day: 1, coins: 25),
    LoginReward(day: 2, hints: 1),
    LoginReward(day: 3, coins: 50),
    LoginReward(day: 4, hints: 2),
    LoginReward(day: 5, coins: 100),
    LoginReward(day: 6, hints: 2),
    LoginReward(day: 7, coins: 250),
  ];

  static LoginReward rewardForCycleDay(int cycleDay) =>
      loginCycle[(cycleDay.clamp(1, 7)) - 1];

  // --- Date helpers ---------------------------------------------------------

  static String dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  static DateTime parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) throw FormatException('Bad date key "$key"');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
  }

  static String previousDateKey(DateTime date) => dateKey(DateTime(date.year, date.month, date.day - 1));

  // --- Daily login ----------------------------------------------------------

  /// Whether today's login reward is still available.
  static bool canClaimLoginReward(PlayerProgress progress, DateTime now) =>
      progress.lastLoginRewardKey != dateKey(now);

  /// The cycle day (1..7) that would be claimed if the player claims today.
  static int pendingLoginCycleDay(PlayerProgress progress, DateTime now) {
    if (progress.lastLoginRewardKey == dateKey(now)) return progress.loginCycleDay.clamp(1, 7);
    if (progress.lastLoginRewardKey == previousDateKey(now)) {
      return progress.loginCycleDay % 7 + 1;
    }
    return 1;
  }

  /// Claims today's login reward. Safe to call twice: the second call is a
  /// no-op that returns the already claimed reward.
  static LoginClaim claimLoginReward(PlayerProgress progress, DateTime now) {
    final today = dateKey(now);
    if (progress.lastLoginRewardKey == today) {
      final existing = rewardForCycleDay(progress.loginCycleDay.clamp(1, 7));
      return LoginClaim(progress: progress, reward: existing, cycleDay: progress.loginCycleDay.clamp(1, 7));
    }
    final cycleDay = pendingLoginCycleDay(progress, now);
    final reward = rewardForCycleDay(cycleDay);
    final updated = progress.copyWith(
      coins: progress.coins + reward.coins,
      hints: progress.hints + reward.hints,
      coinsEarnedTotal: progress.coinsEarnedTotal + reward.coins,
      hintsPurchasedTotal: progress.hintsPurchasedTotal + reward.hints,
      loginCycleDay: cycleDay,
      lastLoginRewardKey: today,
    );
    return LoginClaim(progress: updated, reward: reward, cycleDay: cycleDay);
  }

  // --- Hints ----------------------------------------------------------------

  /// Tops up the hint wallet once per calendar day for free players.
  static PlayerProgress refillHintsIfNeeded(PlayerProgress progress, DateTime now) {
    final today = dateKey(now);
    if (progress.hintRefillKey == today) return progress;
    final toppedUp = progress.hints < freeHintsPerDay ? freeHintsPerDay : progress.hints;
    return progress.copyWith(hints: toppedUp, hintRefillKey: today);
  }

  /// Consumes one hint token. Premium players never consume tokens.
  static PlayerProgress consumeHint(PlayerProgress progress, {required bool premium}) {
    final updated = progress.copyWith(hintsUsedTotal: progress.hintsUsedTotal + 1);
    if (premium) return updated;
    return updated.copyWith(hints: (progress.hints - 1).clamp(0, 1 << 30));
  }

  static bool canUseHint(PlayerProgress progress, {required bool isPremium}) => isPremium || progress.hints > 0;

  // --- Campaign level rewards -----------------------------------------------

  /// Coins for completing a level. First completions pay the full reward;
  /// replays pay a small star bonus to keep the economy healthy.
  static int levelCoinReward({
    required int stars,
    required int arrowCount,
    required int difficulty,
    required bool firstCompletion,
  }) {
    if (!firstCompletion) return 5 + stars * 3;
    return 10 + arrowCount ~/ 2 + difficulty * 5 + (stars >= 3 ? 10 : 0);
  }

  // --- Daily challenge rewards ----------------------------------------------

  static int dailyStreakBonus(int streak) => (streak.clamp(1, 7)) * 10;

  /// Applies the first-completion-of-the-day reward for a daily challenge.
  /// Returns [DailyRewardResult.alreadyRewarded] = true when today's reward
  /// was already granted (replays never pay twice).
  static DailyRewardResult applyDailyChallengeResult({
    required PlayerProgress progress,
    required String dateKey,
    required int stars,
    required int movesUsed,
    required int timeSeconds,
    required int baseCoins,
  }) {
    final existing = progress.dailyResults[dateKey];
    final hadCompleted = existing?.completed ?? false;

    if (hadCompleted) {
      // Keep the best stars/time, never pay again.
      final improved = existing!.copyWith(
        stars: stars > existing.stars ? stars : existing.stars,
        timeSeconds: existing.timeSeconds == 0 || timeSeconds < existing.timeSeconds ? timeSeconds : existing.timeSeconds,
        attempts: existing.attempts + 1,
      );
      return DailyRewardResult(
        progress: progress.copyWith(
          dailyResults: {...progress.dailyResults, dateKey: improved},
          fastestDailySeconds: _minNonZero(progress.fastestDailySeconds, timeSeconds),
        ),
        coinsAwarded: 0,
        baseCoins: 0,
        streakBonus: 0,
        newStreak: progress.dailyStreak,
        alreadyRewarded: true,
      );
    }

    final date = parseDateKey(dateKey);
    final yesterdayKey = previousDateKey(date);
    final continuesStreak = progress.lastDailyCompletedKey == yesterdayKey;
    final newStreak = continuesStreak ? progress.dailyStreak + 1 : 1;
    final streakBonus = dailyStreakBonus(newStreak);
    final result = DailyResult(
      dateKey: dateKey,
      completed: true,
      stars: stars,
      movesUsed: movesUsed,
      timeSeconds: timeSeconds,
      coinsEarned: baseCoins + streakBonus,
      attempts: (existing?.attempts ?? 0) + 1,
    );
    final updated = progress.copyWith(
      coins: progress.coins + baseCoins + streakBonus,
      coinsEarnedTotal: progress.coinsEarnedTotal + baseCoins + streakBonus,
      dailyResults: {...progress.dailyResults, dateKey: result},
      dailyStreak: newStreak,
      bestDailyStreak: newStreak > progress.bestDailyStreak ? newStreak : progress.bestDailyStreak,
      lastDailyCompletedKey: dateKey,
      fastestDailySeconds: _minNonZero(progress.fastestDailySeconds, timeSeconds),
    );
    return DailyRewardResult(
      progress: updated,
      coinsAwarded: baseCoins + streakBonus,
      baseCoins: baseCoins,
      streakBonus: streakBonus,
      newStreak: newStreak,
      alreadyRewarded: false,
    );
  }

  /// Records a failed daily attempt without granting any reward.
  static PlayerProgress recordDailyAttempt(PlayerProgress progress, String dateKey) {
    final existing = progress.dailyResults[dateKey];
    if (existing != null) {
      return progress.copyWith(
        dailyResults: {...progress.dailyResults, dateKey: existing.copyWith(attempts: existing.attempts + 1)},
      );
    }
    return progress.copyWith(
      dailyResults: {
        ...progress.dailyResults,
        dateKey: DailyResult(dateKey: dateKey, completed: false, attempts: 1),
      },
    );
  }

  /// The reward the player would get for completing today's challenge now.
  static int previewDailyCoins(PlayerProgress progress, String dateKey, int baseCoins, int stars) {
    final date = parseDateKey(dateKey);
    final continues = progress.lastDailyCompletedKey == previousDateKey(date);
    final streak = continues ? progress.dailyStreak + 1 : 1;
    return baseCoins + stars * 25 + dailyStreakBonus(streak);
  }

  static int _minNonZero(int current, int candidate) {
    if (candidate <= 0) return current;
    if (current == 0 || candidate < current) return candidate;
    return current;
  }
}
