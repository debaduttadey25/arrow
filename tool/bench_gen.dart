// ignore_for_file: avoid_print
import 'package:arrow_escape/game_engine/level_plan.dart';
import 'package:arrow_escape/game_engine/puzzle_generator.dart';

void main(List<String> args) {
  final from = int.parse(args[0]);
  final to = int.parse(args[1]);
  const baseSeed = 20261228;
  const gen = PuzzleGenerator();
  final sw = Stopwatch()..start();
  for (var id = from; id <= to; id++) {
    final plan = LevelPlan.forLevel(id);
    final seed = baseSeed + id * 7919;
    final t0 = sw.elapsedMilliseconds;
    try {
      final g = gen.generate(plan.toSpec(), seed);
      print('L$id ${plan.size} ${plan.shape.name} arrows=${g.metrics.arrowCount} '
          'density=${g.metrics.density} time=${sw.elapsedMilliseconds - t0}ms');
    } catch (e) {
      print('L$id FAILED after ${sw.elapsedMilliseconds - t0}ms');
    }
  }
}
