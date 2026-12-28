import 'package:meta/meta.dart';

/// Persisted best result for one campaign level.
@immutable
class LevelRecord {
  const LevelRecord({
    this.stars = 0,
    this.completions = 0,
    this.bestMoves = 0,
    this.bestTimeMs = 0,
    this.playCount = 0,
  });

  /// Best star rating achieved (0..3).
  final int stars;

  /// Total number of times the level was completed.
  final int completions;

  /// Fewest taps (escapes + blocked taps) used in a completion.
  final int bestMoves;

  /// Fastest completion in milliseconds.
  final int bestTimeMs;

  /// Number of times the level was started.
  final int playCount;

  bool get isCompleted => completions > 0;

  LevelRecord copyWith({
    int? stars,
    int? completions,
    int? bestMoves,
    int? bestTimeMs,
    int? playCount,
  }) =>
      LevelRecord(
        stars: stars ?? this.stars,
        completions: completions ?? this.completions,
        bestMoves: bestMoves ?? this.bestMoves,
        bestTimeMs: bestTimeMs ?? this.bestTimeMs,
        playCount: playCount ?? this.playCount,
      );

  /// Returns a record updated with a fresh completion result.
  LevelRecord withCompletion({required int stars, required int moves, required int timeMs}) {
    final firstTime = completions == 0;
    return copyWith(
      stars: stars > this.stars ? stars : this.stars,
      completions: completions + 1,
      bestMoves: firstTime || moves < bestMoves ? moves : bestMoves,
      bestTimeMs: firstTime || timeMs < bestTimeMs ? timeMs : bestTimeMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'stars': stars,
        'completions': completions,
        'bestMoves': bestMoves,
        'bestTimeMs': bestTimeMs,
        'playCount': playCount,
      };

  factory LevelRecord.fromJson(Map<String, dynamic> json) => LevelRecord(
        stars: (json['stars'] as int? ?? 0).clamp(0, 3),
        completions: json['completions'] as int? ?? 0,
        bestMoves: json['bestMoves'] as int? ?? 0,
        bestTimeMs: json['bestTimeMs'] as int? ?? 0,
        playCount: json['playCount'] as int? ?? 0,
      );

  @override
  bool operator ==(Object other) =>
      other is LevelRecord &&
      other.stars == stars &&
      other.completions == completions &&
      other.bestMoves == bestMoves &&
      other.bestTimeMs == bestTimeMs &&
      other.playCount == playCount;

  @override
  int get hashCode => Object.hash(stars, completions, bestMoves, bestTimeMs, playCount);
}
