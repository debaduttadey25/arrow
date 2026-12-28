import 'dart:math';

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

    // (rows, cols, arrows, shapes, title, tier)
    late final int rows, cols, arrows;
    late final Map<String, int> shapes;
    late final String title, tier;
    switch (weekday) {
      case DateTime.monday:
        rows = 6; cols = 6; arrows = 14; shapes = LevelSpec.bendShapes; title = 'Fresh Start Monday'; tier = 'Warm-up';
      case DateTime.tuesday:
        rows = 6; cols = 6; arrows = 16; shapes = LevelSpec.bendShapes; title = 'Twisty Tuesday'; tier = 'Warm-up';
      case DateTime.wednesday:
        rows = 6; cols = 7; arrows = 17; shapes = LevelSpec.complexShapes; title = 'Midweek Maze'; tier = 'Tricky';
      case DateTime.thursday:
        rows = 6; cols = 7; arrows = 19; shapes = LevelSpec.complexShapes; title = 'Think It Through'; tier = 'Tricky';
      case DateTime.friday:
        rows = 7; cols = 7; arrows = 21; shapes = LevelSpec.complexShapes; title = 'Friday Challenge'; tier = 'Hard';
      case DateTime.saturday:
        rows = 7; cols = 7; arrows = 23; shapes = LevelSpec.complexShapes; title = 'Saturday Showdown'; tier = 'Hard';
      default:
        rows = 7; cols = 8; arrows = 22; shapes = LevelSpec.denseComplexShapes; title = 'Sunday Special'; tier = 'Expert';
    }

    final seed = (day.year * 10000 + day.month * 100 + day.day) + seedSalt;
    final spec = LevelSpec(
      rows: rows,
      cols: cols,
      arrowCount: arrows,
      shapes: shapes,
      minBlockedAtStart: max(3, (arrows * 0.35).ceil()),
      minBlockingLinks: max(6, (arrows * 0.5).ceil()),
      minChainLength: 3,
      difficulty: weekday >= 5 ? 4 : 3,
    );
    final generated = const PuzzleGenerator().generate(spec, seed, maxAttempts: 200);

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
