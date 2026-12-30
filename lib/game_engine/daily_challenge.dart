import 'difficulty_metrics.dart';
import 'level_spec.dart';
import 'puzzle.dart';
import 'puzzle_generator.dart';

/// A daily challenge: the same puzzle for every player on a given calendar
/// day, generated deterministically from the date with a move limit and a
/// countdown timer.
class DailyChallenge {
  DailyChallenge._({
    required this.date,
    required this.dateKey,
    required this.title,
    required this.generated,
    required this.moveLimit,
    required this.timeLimitSeconds,
    required this.baseCoinReward,
    required this.tierLabel,
  });

  final DateTime date;

  /// `yyyy-MM-dd` key used for persistence and as the generator seed.
  final String dateKey;

  /// Human readable theme for the day, e.g. "Sunday Special".
  final String title;

  final GeneratedLevel generated;
  final int moveLimit;
  final int timeLimitSeconds;
  final int baseCoinReward;
  final String tierLabel;

  Puzzle get puzzle => generated.puzzle;
  List<int> get solution => generated.solution;
  DifficultyMetrics get metrics => generated.metrics;
  int get arrowCount => generated.puzzle.arrows.length;

  /// Coins for the base reward plus a per-star bonus.
  int coinsForStars(int stars) => baseCoinReward + stars * 25;

  static String keyFor(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Builds (and verifies) the challenge for [date]. Only the calendar date
  /// component is used, so the result is stable for the whole day.
  static DailyChallenge forDate(DateTime date, {int seedSalt = 0}) {
    final day = DateTime(date.year, date.month, date.day);
    final key = keyFor(day);
    final weekday = day.weekday; // 1 = Monday .. 7 = Sunday

    // (board size, shape, longest arrow, title, tier)
    final (int size, BoardShape shape, int length, String title, String tier) = switch (weekday) {
      DateTime.monday => (9, BoardShape.circle, 5, 'Fresh Start Monday', 'Warm-up'),
      DateTime.tuesday => (10, BoardShape.diamond, 5, 'Twisty Tuesday', 'Warm-up'),
      DateTime.wednesday => (11, BoardShape.hexagon, 6, 'Midweek Maze', 'Tricky'),
      DateTime.thursday => (12, BoardShape.triangle, 7, 'Think It Through', 'Tricky'),
      DateTime.friday => (13, BoardShape.plus, 7, 'Friday Challenge', 'Hard'),
      DateTime.saturday => (14, BoardShape.ring, 8, 'Saturday Showdown', 'Hard'),
      _ => (14, BoardShape.heart, 9, 'Sunday Special', 'Expert'),
    };

    final seed = (day.year * 10000 + day.month * 100 + day.day) + seedSalt;
    final spec = LevelSpec(rows: size, cols: size, shape: shape, maxArrowLength: length);
    final generated = const PuzzleGenerator().generate(spec, seed);
    final arrows = generated.puzzle.arrows.length;

    // Extra moves beyond the minimum needed, and a generous countdown so the
    // move limit is the primary pressure.
    final moveBonus = weekday == DateTime.sunday ? 3 : 2;
    final seconds = 75 + arrows * 4;

    return DailyChallenge._(
      date: day,
      dateKey: key,
      title: title,
      generated: generated,
      moveLimit: arrows + moveBonus,
      timeLimitSeconds: seconds,
      baseCoinReward: 60 + arrows * 5,
      tierLabel: tier,
    );
  }
}
