// ignore_for_file: avoid_print
import 'package:arrow_escape/game_engine/level_plan.dart';
import 'package:arrow_escape/game_engine/puzzle_generator.dart';

void main(List<String> args) {
  final from = int.parse(args[0]);
  final to = int.parse(args[1]);
  final maxAttempts = args.length > 2 ? int.parse(args[2]) : 1000;
  const baseSeed = 20261228;
  const gen = PuzzleGenerator();
  final sw = Stopwatch()..start();
  for (var id = from; id <= to; id++) {
    final plan = LevelPlan.forLevel(id);
    final seed = baseSeed + id * 7919;
    final t0 = sw.elapsedMilliseconds;
    try {
      final g = gen.generate(plan.toSpec(), seed, maxAttempts: maxAttempts);
      print('L$id ${plan.rows}x${plan.cols} arrows=${plan.arrowCount} '
          'blocked=${g.metrics.blockedAtStart}/${plan.minBlockedAtStart} '
          'links=${g.metrics.blockingLinks}/${plan.minBlockingLinks} '
          'chain=${g.metrics.maxChainLength}/${plan.minChainLength} '
          'attempts=${g.attempts} time=${sw.elapsedMilliseconds - t0}ms');
    } catch (e) {
      print('L$id FAILED after ${sw.elapsedMilliseconds - t0}ms');
    }
  }
}
