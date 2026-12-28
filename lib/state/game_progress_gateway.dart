import '../features/rewards/reward_rules.dart';

/// The slice of player progress that gameplay needs. Keeping this an interface
/// lets `GameController` stay UI-free and makes progression unit testable.
abstract interface class GameProgressGateway {
  /// Whether the player currently has an active premium entitlement.
  bool get isPremium;

  /// Spends one hint token (premium never runs out). Returns false when the
  /// player has no hints left.
  bool consumeHint();

  /// Records that the player used undo.
  void recordUndo();

  /// Adds play statistics for a finished (or abandoned) session.
  void recordPlayStats({required int taps, required int seconds});

  /// Saves a campaign level completion and grants its coin reward.
  LevelRewardOutcome completeLevel({
    required int levelId,
    required int stars,
    required int moves,
    required int timeMs,
    required int arrowCount,
    required int difficulty,
  });

  /// Saves a daily challenge completion (rewards only the first time per day).
  DailyRewardResult applyDailyResult({
    required String dateKey,
    required int stars,
    required int movesUsed,
    required int timeSeconds,
    required int baseCoins,
  });

  /// Records a failed daily attempt (no rewards).
  void recordDailyFailure(String dateKey);
}
