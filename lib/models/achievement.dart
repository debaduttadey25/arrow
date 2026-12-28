import 'player_progress.dart';

/// Definition of an achievement. Progress is always derived from the save
/// file, so achievements cannot get out of sync with actual play.
class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.target,
    required this.rewardCoins,
    required this.iconKey,
    required this.progressOf,
  });

  final String id;
  final String title;
  final String description;
  final int target;
  final int rewardCoins;

  /// Semantic icon name mapped to a Material icon in the UI layer.
  final String iconKey;

  /// Current progress (0..target+) given the save file and entitlement state.
  final int Function(PlayerProgress progress, bool isPremium) progressOf;
}

/// Achievement with its live progress and claim state.
class AchievementStatus {
  const AchievementStatus({
    required this.definition,
    required this.progress,
    required this.unlocked,
    required this.claimed,
  });

  final AchievementDef definition;
  final int progress;
  final bool unlocked;
  final bool claimed;

  bool get claimable => unlocked && !claimed;

  double get ratio => definition.target == 0 ? 1 : (progress / definition.target).clamp(0, 1).toDouble();
}

abstract final class Achievements {
  static int _fastDaily(PlayerProgress p, bool _) =>
      (p.fastestDailySeconds > 0 && p.fastestDailySeconds < 60) ? 1 : 0;

  static final List<AchievementDef> all = [
    AchievementDef(
      id: 'first_steps',
      title: 'First Escape',
      description: 'Complete your first level',
      target: 1,
      rewardCoins: 50,
      iconKey: 'flag',
      progressOf: (p, _) => p.levelsCompleted,
    ),
    AchievementDef(
      id: 'getting_going',
      title: 'Getting Going',
      description: 'Complete 10 levels',
      target: 10,
      rewardCoins: 100,
      iconKey: 'star',
      progressOf: (p, _) => p.levelsCompleted,
    ),
    AchievementDef(
      id: 'half_way',
      title: 'Halfway Hero',
      description: 'Complete 50 levels',
      target: 50,
      rewardCoins: 250,
      iconKey: 'medal',
      progressOf: (p, _) => p.levelsCompleted,
    ),
    AchievementDef(
      id: 'escape_master',
      title: 'Escape Master',
      description: 'Complete 100 levels',
      target: 100,
      rewardCoins: 1000,
      iconKey: 'diamond',
      progressOf: (p, _) => p.levelsCompleted,
    ),
    AchievementDef(
      id: 'perfect_eye',
      title: 'Perfect Eye',
      description: 'Earn 3 stars on 10 levels',
      target: 10,
      rewardCoins: 150,
      iconKey: 'sparkle',
      progressOf: (p, _) => p.perfectLevels,
    ),
    AchievementDef(
      id: 'star_collector',
      title: 'Star Collector',
      description: 'Collect 150 stars',
      target: 150,
      rewardCoins: 200,
      iconKey: 'stars',
      progressOf: (p, _) => p.totalStars,
    ),
    AchievementDef(
      id: 'daily_habit',
      title: 'Daily Habit',
      description: 'Complete 7 daily challenges',
      target: 7,
      rewardCoins: 200,
      iconKey: 'fire',
      progressOf: (p, _) => p.dailyChallengesCompleted,
    ),
    AchievementDef(
      id: 'streak_seven',
      title: 'Unstoppable',
      description: 'Reach a 7-day daily streak',
      target: 7,
      rewardCoins: 300,
      iconKey: 'bolt',
      progressOf: (p, _) => p.bestDailyStreak,
    ),
    AchievementDef(
      id: 'quick_thinker',
      title: 'Quick Thinker',
      description: 'Finish a daily challenge in under 60 seconds',
      target: 1,
      rewardCoins: 150,
      iconKey: 'timer',
      progressOf: _fastDaily,
    ),
    AchievementDef(
      id: 'hint_enthusiast',
      title: 'Little Help',
      description: 'Use 25 hints',
      target: 25,
      rewardCoins: 100,
      iconKey: 'bulb',
      progressOf: (p, _) => p.hintsUsedTotal,
    ),
    AchievementDef(
      id: 'undo_artist',
      title: 'No Regrets',
      description: 'Use undo 10 times',
      target: 10,
      rewardCoins: 100,
      iconKey: 'undo',
      progressOf: (p, _) => p.undosUsed,
    ),
    AchievementDef(
      id: 'deep_pockets',
      title: 'Coin Collector',
      description: 'Earn 1,000 coins in total',
      target: 1000,
      rewardCoins: 150,
      iconKey: 'savings',
      progressOf: (p, _) => p.coinsEarnedTotal,
    ),
    AchievementDef(
      id: 'premium_supporter',
      title: 'Premium Supporter',
      description: 'Become an Arrow Escape Premium member',
      target: 1,
      rewardCoins: 300,
      iconKey: 'crown',
      progressOf: (p, isPremium) => isPremium ? 1 : 0,
    ),
  ];

  static AchievementDef? byId(String id) {
    for (final a in all) {
      if (a.id == id) return a;
    }
    return null;
  }

  static List<AchievementStatus> evaluate(PlayerProgress progress, {required bool isPremium}) {
    return [
      for (final def in all)
        AchievementStatus(
          definition: def,
          progress: def.progressOf(progress, isPremium).clamp(0, def.target),
          unlocked: def.progressOf(progress, isPremium) >= def.target,
          claimed: progress.claimedAchievements.contains(def.id),
        ),
    ];
  }

  static int claimableCount(PlayerProgress progress, {required bool isPremium}) =>
      evaluate(progress, isPremium: isPremium).where((s) => s.claimable).length;
}
