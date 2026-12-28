import '../../game_engine/level_catalog.dart';
import '../../game_engine/level_definition.dart';
import '../../models/player_progress.dart';

/// Pure campaign unlock and "continue" rules.
abstract final class Progression {
  /// A level is unlocked when it is free (or the player has premium) and the
  /// previous level has been completed. Level 1 is always unlocked.
  static bool isLevelUnlocked(
    LevelDefinition level,
    PlayerProgress progress, {
    required bool isPremium,
  }) {
    if (level.isPremium && !isPremium) return false;
    if (level.id == 1) return true;
    return progress.recordFor(level.id - 1).isCompleted;
  }

  /// Whether the level can be started right now.
  static bool canPlay(LevelDefinition level, PlayerProgress progress, {required bool isPremium}) =>
      isLevelUnlocked(level, progress, isPremium: isPremium);

  /// Why a level is locked, for the UI lock badge.
  static LevelLockReason lockReason(
    LevelDefinition level,
    PlayerProgress progress, {
    required bool isPremium,
  }) {
    if (isLevelUnlocked(level, progress, isPremium: isPremium)) return LevelLockReason.none;
    if (level.isPremium && !isPremium) return LevelLockReason.premium;
    return LevelLockReason.previousLevel;
  }

  /// Highest level id in the contiguous unlocked prefix.
  static int highestUnlockedId(LevelCatalog catalog, PlayerProgress progress, {required bool isPremium}) {
    var highest = 1;
    for (final level in catalog.levels) {
      if (isLevelUnlocked(level, progress, isPremium: isPremium)) {
        highest = level.id;
      } else if (level.id > highest) {
        // Stop at the first locked level (later ones depend on it).
        break;
      }
    }
    return highest;
  }

  /// The level the Continue / Play button should open.
  ///
  /// Prefers the last played level when it is playable and unfinished, then
  /// the first unlocked unfinished level, and finally the highest unlocked
  /// level for replays (or null if the catalog is empty).
  static LevelDefinition? nextLevelToPlay(LevelCatalog catalog, PlayerProgress progress, {required bool isPremium}) {
    if (catalog.length == 0) return null;
    final lastId = progress.lastPlayedLevelId;
    if (lastId != null && catalog.contains(lastId)) {
      final last = catalog.byId(lastId);
      if (isLevelUnlocked(last, progress, isPremium: isPremium) && !progress.recordFor(lastId).isCompleted) {
        return last;
      }
    }
    for (final level in catalog.levels) {
      if (isLevelUnlocked(level, progress, isPremium: isPremium) && !progress.recordFor(level.id).isCompleted) {
        return level;
      }
    }
    return catalog.byId(highestUnlockedId(catalog, progress, isPremium: isPremium));
  }

  /// Level that follows [levelId] when tapping "Next" on the result screen.
  /// Skips locked levels (e.g. premium vault for free players). Null when
  /// there is nothing left to play.
  static LevelDefinition? levelAfter(
    LevelCatalog catalog,
    int levelId,
    PlayerProgress progress, {
    required bool isPremium,
  }) {
    final nextId = levelId + 1;
    if (!catalog.contains(nextId)) return null;
    final next = catalog.byId(nextId);
    if (!isLevelUnlocked(next, progress, isPremium: isPremium)) return null;
    return next;
  }

  /// Stars earned in a chapter.
  static int chapterStars(LevelCatalog catalog, LevelChapter chapter, PlayerProgress progress) {
    var stars = 0;
    for (final level in catalog.inChapter(chapter)) {
      stars += progress.recordFor(level.id).stars;
    }
    return stars;
  }

  /// Stars available in a chapter.
  static int chapterMaxStars(LevelChapter chapter) => chapter.levelCount * 3;

  /// Total stars earned across the campaign.
  static int totalCatalogStars(LevelCatalog catalog, PlayerProgress progress) {
    var stars = 0;
    for (final level in catalog.levels) {
      stars += progress.recordFor(level.id).stars;
    }
    return stars;
  }
}

enum LevelLockReason { none, previousLevel, premium }
