import 'package:meta/meta.dart';

/// Persisted result of one daily challenge attempt.
@immutable
class DailyResult {
  const DailyResult({
    required this.dateKey,
    required this.completed,
    this.stars = 0,
    this.movesUsed = 0,
    this.timeSeconds = 0,
    this.coinsEarned = 0,
    this.attempts = 1,
  });

  /// `yyyy-MM-dd`.
  final String dateKey;
  final bool completed;

  /// Best stars (0..3) for the day.
  final int stars;
  final int movesUsed;
  final int timeSeconds;

  /// Coins granted for this day (only on first completion).
  final int coinsEarned;
  final int attempts;

  DailyResult copyWith({
    bool? completed,
    int? stars,
    int? movesUsed,
    int? timeSeconds,
    int? coinsEarned,
    int? attempts,
  }) =>
      DailyResult(
        dateKey: dateKey,
        completed: completed ?? this.completed,
        stars: stars ?? this.stars,
        movesUsed: movesUsed ?? this.movesUsed,
        timeSeconds: timeSeconds ?? this.timeSeconds,
        coinsEarned: coinsEarned ?? this.coinsEarned,
        attempts: attempts ?? this.attempts,
      );

  Map<String, dynamic> toJson() => {
        'date': dateKey,
        'completed': completed,
        'stars': stars,
        'moves': movesUsed,
        'time': timeSeconds,
        'coins': coinsEarned,
        'attempts': attempts,
      };

  factory DailyResult.fromJson(Map<String, dynamic> json) => DailyResult(
        dateKey: json['date'] as String,
        completed: json['completed'] as bool? ?? false,
        stars: (json['stars'] as int? ?? 0).clamp(0, 3),
        movesUsed: json['moves'] as int? ?? 0,
        timeSeconds: json['time'] as int? ?? 0,
        coinsEarned: json['coins'] as int? ?? 0,
        attempts: json['attempts'] as int? ?? 1,
      );

  @override
  bool operator ==(Object other) =>
      other is DailyResult &&
      other.dateKey == dateKey &&
      other.completed == completed &&
      other.stars == stars &&
      other.movesUsed == movesUsed &&
      other.timeSeconds == timeSeconds &&
      other.coinsEarned == coinsEarned &&
      other.attempts == attempts;

  @override
  int get hashCode => Object.hash(dateKey, completed, stars, movesUsed, timeSeconds, coinsEarned, attempts);
}
