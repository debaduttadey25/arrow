/// Parameters describing the kind of puzzle a generator should build.
class LevelSpec {
  const LevelSpec({
    required this.rows,
    required this.cols,
    required this.arrowCount,
    this.shapes = defaultShapes,
    this.minBlockedAtStart = 0,
    this.minBlockingLinks = 0,
    this.minChainLength = 1,
    this.difficulty = 1,
  }) : assert(arrowCount > 0);

  final int rows;
  final int cols;
  final int arrowCount;

  /// Shape ids the generator may use, with relative weights.
  /// See [LevelSpec.defaultShapes] and [LevelSpec.hardShapes] etc.
  final Map<String, int> shapes;

  final int minBlockedAtStart;
  final int minBlockingLinks;
  final int minChainLength;

  /// Intended 1..5 difficulty grade, stored alongside generated levels.
  final int difficulty;

  int get totalCells => rows * cols;

  static const Map<String, int> defaultShapes = {
    'single': 4,
    'line2': 7,
    'line3': 5,
  };

  /// Adds bends and longer arrows for mid-game boards.
  static const Map<String, int> bendShapes = {
    'single': 4,
    'line2': 7,
    'line3': 5,
    'bend3r': 3,
    'bend3l': 3,
  };

  /// Adds length-4 shapes for late-game boards.
  static const Map<String, int> complexShapes = {
    'single': 5,
    'line2': 7,
    'line3': 5,
    'line4': 2,
    'bend3r': 3,
    'bend3l': 3,
    'hook4r': 1,
    'hook4l': 1,
    'zig4r': 1,
    'zig4l': 1,
  };

  /// Late-game boards are dense, so shorter shapes dominate.
  static const Map<String, int> denseComplexShapes = {
    'single': 8,
    'line2': 8,
    'line3': 4,
    'line4': 1,
    'bend3r': 3,
    'bend3l': 3,
    'hook4r': 1,
    'hook4l': 1,
    'zig4r': 1,
    'zig4l': 1,
  };

  LevelSpec copyWith({
    int? rows,
    int? cols,
    int? arrowCount,
    Map<String, int>? shapes,
    int? minBlockedAtStart,
    int? minBlockingLinks,
    int? minChainLength,
    int? difficulty,
  }) =>
      LevelSpec(
        rows: rows ?? this.rows,
        cols: cols ?? this.cols,
        arrowCount: arrowCount ?? this.arrowCount,
        shapes: shapes ?? this.shapes,
        minBlockedAtStart: minBlockedAtStart ?? this.minBlockedAtStart,
        minBlockingLinks: minBlockingLinks ?? this.minBlockingLinks,
        minChainLength: minChainLength ?? this.minChainLength,
        difficulty: difficulty ?? this.difficulty,
      );
}
