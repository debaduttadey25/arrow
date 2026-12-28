import 'dart:math';

import 'level_spec.dart';

/// Declarative difficulty curve for the 120 campaign levels.
///
/// Levels 1..100 are included with the free game; 101..120 are premium
/// "Vault" levels. [LevelPlan.forLevel] is the single source of truth used
/// both by `tool/build_levels.dart` and by tests.
class LevelPlan {
  const LevelPlan({
    required this.id,
    required this.rows,
    required this.cols,
    required this.arrowCount,
    required this.difficulty,
    required this.isPremium,
    required this.shapes,
    required this.minBlockedAtStart,
    required this.minBlockingLinks,
    required this.minChainLength,
  });

  final int id;
  final int rows;
  final int cols;
  final int arrowCount;

  /// 1 (easy) .. 5 (expert).
  final int difficulty;
  final bool isPremium;
  final Map<String, int> shapes;
  final int minBlockedAtStart;
  final int minBlockingLinks;
  final int minChainLength;

  static const int totalLevels = 120;
  static const int standardLevels = 100;

  static const List<_Band> _bands = [
    _Band(1, 4, 4, 4, 4, 5, LevelSpec.defaultShapes),
    _Band(5, 10, 4, 5, 7, 10, LevelSpec.defaultShapes),
    _Band(11, 18, 5, 5, 9, 13, LevelSpec.bendShapes),
    _Band(19, 28, 5, 6, 11, 16, LevelSpec.bendShapes),
    _Band(29, 40, 6, 6, 14, 19, LevelSpec.bendShapes),
    _Band(41, 52, 6, 7, 17, 22, LevelSpec.complexShapes),
    _Band(53, 64, 6, 8, 20, 25, LevelSpec.complexShapes),
    _Band(65, 76, 7, 7, 22, 28, LevelSpec.complexShapes),
    _Band(77, 88, 7, 8, 26, 31, LevelSpec.denseComplexShapes),
    _Band(89, 100, 8, 8, 29, 35, LevelSpec.denseComplexShapes),
    _Band(101, 110, 8, 8, 33, 38, LevelSpec.denseComplexShapes),
    _Band(111, 120, 9, 9, 36, 42, LevelSpec.denseComplexShapes),
  ];

  static int difficultyForLevel(int id) {
    if (id <= 12) return 1;
    if (id <= 32) return 2;
    if (id <= 56) return 3;
    if (id <= 84) return 4;
    return 5;
  }

  factory LevelPlan.forLevel(int id) {
    if (id < 1 || id > totalLevels) {
      throw RangeError.range(id, 1, totalLevels, 'id');
    }
    final band = _bands.firstWhere((b) => id >= b.from && id <= b.to);
    final span = band.to - band.from;
    final t = span == 0 ? 0.0 : (id - band.from) / span;
    final arrows = (band.minArrows + (band.maxArrows - band.minArrows) * t).round();
    final difficulty = difficultyForLevel(id);
    final premium = id > standardLevels;

    // Difficulty guarantees passed to the generator. Low tiers stay relaxed so
    // early boards are friendly; high tiers demand real blocking chains.
    final int minBlocked;
    final int minLinks;
    final int minChain;
    switch (difficulty) {
      case 1:
        minBlocked = id == 1 ? 0 : min(2, arrows - 1);
        minLinks = id == 1 ? 0 : min(2, arrows - 1);
        minChain = id == 1 ? 1 : 2;
      case 2:
        minBlocked = max(2, (arrows * 0.22).ceil());
        minLinks = max(3, (arrows * 0.3).ceil());
        minChain = 3;
      case 3:
        minBlocked = max(4, (arrows * 0.3).ceil());
        minLinks = max(6, (arrows * 0.42).ceil());
        minChain = 3;
      case 4:
        minBlocked = max(7, (arrows * 0.38).ceil());
        minLinks = max(12, (arrows * 0.55).ceil());
        minChain = 4;
      default:
        minBlocked = max(10, (arrows * 0.42).ceil());
        minLinks = max(18, (arrows * 0.65).ceil());
        minChain = 4;
    }

    return LevelPlan(
      id: id,
      rows: band.rows,
      cols: band.cols,
      arrowCount: arrows,
      difficulty: difficulty,
      isPremium: premium,
      shapes: band.shapes,
      minBlockedAtStart: minBlocked,
      minBlockingLinks: minLinks,
      minChainLength: minChain,
    );
  }

  LevelSpec toSpec() => LevelSpec(
        rows: rows,
        cols: cols,
        arrowCount: arrowCount,
        shapes: shapes,
        minBlockedAtStart: minBlockedAtStart,
        minBlockingLinks: minBlockingLinks,
        minChainLength: minChainLength,
        difficulty: difficulty,
      );
}

class _Band {
  const _Band(this.from, this.to, this.rows, this.cols, this.minArrows, this.maxArrows, this.shapes);
  final int from;
  final int to;
  final int rows;
  final int cols;
  final int minArrows;
  final int maxArrows;
  final Map<String, int> shapes;
}
