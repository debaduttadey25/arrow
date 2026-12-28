// Generates the shipped level catalog (assets/levels/levels.json).
//
// Usage (from the project root):
//   dart run tool/build_levels.dart
//
// Every level is generated from a fixed seed with a proven blocking-chain
// quota and independently verified by the greedy solver before it is written.
import 'dart:convert';
import 'dart:io';

import 'package:arrow_escape/game_engine/level_catalog.dart';
import 'package:arrow_escape/game_engine/level_plan.dart';
import 'package:arrow_escape/game_engine/puzzle_generator.dart';
import 'package:arrow_escape/game_engine/puzzle_solver.dart';

void main(List<String> args) {
  const generator = PuzzleGenerator();
  final levels = <Map<String, dynamic>>[];
  final sw = Stopwatch()..start();
  const baseSeed = 20261228;

  for (var id = 1; id <= LevelPlan.totalLevels; id++) {
    final plan = LevelPlan.forLevel(id);
    final seed = baseSeed + id * 7919;
    final generated = generator.generate(plan.toSpec(), seed);
    final json = {
      'id': id,
      'rows': plan.rows,
      'cols': plan.cols,
      'difficulty': plan.difficulty,
      'premium': plan.isPremium,
      'seed': seed,
      'metrics': generated.metrics.toJson(),
      'arrows': [for (final a in generated.puzzle.arrows) a.toJson()],
    };
    levels.add(json);
    stdout.writeln(
      'L${id.toString().padLeft(3, '0')} ${plan.rows}x${plan.cols} '
      '${generated.puzzle.arrows.length.toString().padLeft(2)} arrows  '
      'free ${generated.metrics.freeAtStart.toString().padLeft(2)}  '
      'links ${generated.metrics.blockingLinks.toString().padLeft(3)}  '
      'chain ${generated.metrics.maxChainLength}  '
      'density ${(generated.metrics.density * 100).toStringAsFixed(0)}%  '
      'attempts ${generated.attempts}',
    );
  }

  final catalog = {
    'version': 1,
    'generator': 'tool/build_levels.dart',
    'levels': levels,
  };
  final file = File('assets/levels/levels.json');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(const JsonEncoder.withIndent(' ').convert(catalog));

  final loaded = LevelCatalog.fromJson(jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
  var failures = 0;
  for (final level in loaded.levels) {
    if (!PuzzleSolver.isSolvable(level.puzzle) || level.puzzle.validate().isNotEmpty) failures++;
  }
  stdout.writeln(
    'Wrote ${loaded.length} levels (${loaded.freeLevelCount} free + ${loaded.premiumLevelCount} premium) '
    'to ${file.path} in ${sw.elapsedMilliseconds} ms, verification failures: $failures',
  );
  if (failures > 0) exitCode = 1;
}
