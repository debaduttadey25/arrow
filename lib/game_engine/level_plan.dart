import 'level_spec.dart';

/// Declarative size, shape and difficulty curve for the 120 campaign levels.
///
/// Levels 1..100 are included with the free game; 101..120 are premium
/// "Vault" levels. [LevelPlan.forLevel] is the single source of truth used
/// by `tool/build_levels.dart`.
class LevelPlan {
  const LevelPlan({
    required this.id,
    required this.size,
    required this.shape,
    required this.maxArrowLength,
    required this.difficulty,
    required this.isPremium,
  });

  final int id;

  /// Rows and columns of the board the shape is drawn in.
  final int size;
  final BoardShape shape;
  final int maxArrowLength;

  /// 1 (easy) .. 5 (expert).
  final int difficulty;
  final bool isPremium;

  int get rows => size;
  int get cols => size;

  static const int totalLevels = 120;
  static const int standardLevels = 100;

  /// (last level of the band, board size, longest arrow)
  static const List<(int, int, int)> _bands = [
    (4, 7, 4),
    (10, 8, 4),
    (18, 9, 5),
    (28, 10, 5),
    (40, 11, 6),
    (52, 12, 7),
    (64, 13, 7),
    (76, 14, 8),
    (88, 15, 8),
    (100, 15, 9),
    (110, 16, 9),
    (120, 17, 10),
  ];

  static int difficultyForLevel(int id) {
    if (id <= 12) return 1;
    if (id <= 32) return 2;
    if (id <= 56) return 3;
    if (id <= 84) return 4;
    return 5;
  }

  /// Shapes cycle level by level; intricate ones wait until there is room.
  static BoardShape shapeForLevel(int id, int size) {
    final available = [
      BoardShape.square,
      BoardShape.diamond,
      BoardShape.circle,
      BoardShape.plus,
      if (size >= 9) ...[BoardShape.heart, BoardShape.triangle, BoardShape.hexagon],
      if (size >= 11) BoardShape.ring,
    ];
    return available[(id - 1) % available.length];
  }

  factory LevelPlan.forLevel(int id) {
    if (id < 1 || id > totalLevels) {
      throw RangeError.range(id, 1, totalLevels, 'id');
    }
    final (_, size, length) = _bands.firstWhere((b) => id <= b.$1);
    return LevelPlan(
      id: id,
      size: size,
      shape: shapeForLevel(id, size),
      maxArrowLength: length,
      difficulty: difficultyForLevel(id),
      isPremium: id > standardLevels,
    );
  }

  LevelSpec toSpec() => LevelSpec(rows: rows, cols: cols, shape: shape, maxArrowLength: maxArrowLength);
}
