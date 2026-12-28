// Verifies every daily challenge for a range of dates generates and solves.
import 'dart:io';

import 'package:arrow_escape/game_engine/daily_challenge.dart';
import 'package:arrow_escape/game_engine/puzzle_solver.dart';

void main(List<String> args) {
  final from = DateTime(2026, 1, 1);
  final to = DateTime(2028, 12, 31);
  final sw = Stopwatch()..start();
  var count = 0;
  var failures = 0;
  var maxAttempts = 0;
  for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1))) {
    final day = DateTime(d.year, d.month, d.day);
    try {
      final c = DailyChallenge.forDate(day);
      if (!PuzzleSolver.isSolvable(c.puzzle) || c.puzzle.validate().isNotEmpty) {
        failures++;
        stdout.writeln('FAILED ${c.dateKey}: invalid/unsolvable');
      }
      if (c.generated.attempts > maxAttempts) maxAttempts = c.generated.attempts;
      count++;
    } catch (e) {
      failures++;
      stdout.writeln('FAILED ${DailyChallenge.keyFor(day)}: $e');
    }
  }
  stdout.writeln('Checked $count daily challenges (2026-2028), failures=$failures, maxAttempts=$maxAttempts, ${sw.elapsedMilliseconds}ms');
  if (failures > 0) exitCode = 1;
}
