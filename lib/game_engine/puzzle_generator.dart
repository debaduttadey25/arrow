import 'dart:math';

import 'arrow_piece.dart';
import 'difficulty_metrics.dart';
import 'direction.dart';
import 'grid_pos.dart';
import 'level_spec.dart';
import 'puzzle.dart';
import 'puzzle_solver.dart';

/// A generated, validated puzzle together with a proven solution.
class GeneratedLevel {
  const GeneratedLevel({
    required this.puzzle,
    required this.solution,
    required this.metrics,
    required this.seed,
    required this.attempts,
  });

  final Puzzle puzzle;

  /// A valid full removal order (proven by the solver).
  final List<int> solution;

  final DifficultyMetrics metrics;
  final int seed;

  /// How many generation attempts were needed (1 = first try).
  final int attempts;
}

/// Fills every cell of a [BoardShape] with winding arrows, solvable by
/// construction and then verified with [PuzzleSolver].
///
/// Arrows are carved out of the solid shape in the order a player could remove
/// them: each new head must look out over cells already carved away. The
/// outermost remaining cell of any row or column always qualifies, so carving
/// never gets stuck and no gaps are left.
class PuzzleGenerator {
  const PuzzleGenerator();

  /// Number of arrow colours in every theme palette.
  static const int colorPaletteSize = 6;

  /// Boards built per request; the one with the fewest stubs wins.
  static const int _tries = 8;

  GeneratedLevel generate(LevelSpec spec, int seed) {
    Puzzle? best;
    var bestScore = double.negativeInfinity;
    var bestAttempt = 0;
    for (var attempt = 0; attempt < _tries; attempt++) {
      final puzzle = _build(spec, Random((seed * 31 + attempt * 40503) & 0x7fffffff));
      final metrics = DifficultyMetrics.of(puzzle);
      final singles = puzzle.arrows.where((a) => a.length == 1).length;
      final score = metrics.blockedAtStart / metrics.arrowCount * 20 + metrics.maxChainLength - singles * 2.0;
      if (score > bestScore) {
        best = puzzle;
        bestScore = score;
        bestAttempt = attempt + 1;
      }
    }
    final solve = PuzzleSolver.solve(best!);
    if (!solve.solvable) throw StateError('Generated an unsolvable ${spec.rows}x${spec.cols} board (seed $seed)');
    return GeneratedLevel(
      puzzle: best,
      solution: solve.order,
      metrics: DifficultyMetrics.of(best),
      seed: seed,
      attempts: bestAttempt,
    );
  }

  Puzzle _build(LevelSpec spec, Random rng) {
    final rows = spec.rows;
    final cols = spec.cols;
    final left = <GridPos>{
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < cols; c++)
          if (spec.shape.contains(r, c, rows, cols)) GridPos(r, c),
    };
    final paths = <List<GridPos>>[]; // tail -> head, in removal order
    final directions = <Direction>[];

    bool onBoard(GridPos p) => p.row >= 0 && p.row < rows && p.col >= 0 && p.col < cols;

    /// Distance to the edge when nothing remains in front of [head], else null.
    int? clearRay(GridPos head, Direction dir) {
      var length = 0;
      for (var p = head.step(dir); onBoard(p); p = p.step(dir)) {
        if (left.contains(p)) return null;
        length++;
      }
      return length;
    }

    int neighbours(GridPos p) => Direction.values.where((d) => left.contains(p.step(d))).length;

    while (left.isNotEmpty) {
      late GridPos head;
      late Direction dir;
      var best = double.negativeInfinity;
      for (final cell in left) {
        for (final d in Direction.values) {
          final ray = clearRay(cell, d);
          if (ray == null) continue;
          // Heads with a neck behind them beat stubs; long views make tangles.
          final score = (left.contains(cell.step(_opposite(d))) ? 100.0 : 0.0) + ray + rng.nextDouble() * 5;
          if (score > best) {
            best = score;
            head = cell;
            dir = d;
          }
        }
      }

      final path = <GridPos>[head];
      var heading = _opposite(dir);
      if (left.contains(head.step(heading))) {
        path.add(head.step(heading));
        final target = 2 + rng.nextInt(spec.maxArrowLength - 1);
        while (path.length < target) {
          GridPos? next;
          Direction? nextHeading;
          var nextScore = double.negativeInfinity;
          for (final d in Direction.values) {
            final p = path.last.step(d);
            if (!left.contains(p) || path.contains(p)) continue;
            final score = -neighbours(p) * 1.0 + (d == heading ? 0.7 : 0) + rng.nextDouble() * 1.4;
            if (score > nextScore) {
              nextScore = score;
              next = p;
              nextHeading = d;
            }
          }
          if (next == null) break;
          path.add(next);
          heading = nextHeading!;
        }
      }
      left.removeAll(path);
      paths.add(path.reversed.toList());
      directions.add(dir);
    }

    final colors = [for (var i = 0; i < paths.length; i++) rng.nextInt(colorPaletteSize)];
    Puzzle assemble() => Puzzle(
          rows: rows,
          cols: cols,
          arrows: [
            for (var i = 0; i < paths.length; i++)
              if (paths[i].isNotEmpty)
                ArrowPiece(id: i + 1, cells: paths[i], direction: directions[i], colorIndex: colors[i]),
          ],
        );

    // Fold one-cell stubs into a neighbouring tail while the board stays solvable.
    var puzzle = assemble();
    for (var i = 0; i < paths.length; i++) {
      if (paths[i].length != 1) continue;
      final stub = paths[i].single;
      for (var j = 0; j < paths.length; j++) {
        if (j == i || paths[j].length < 2) continue;
        final tail = paths[j].first;
        if ((tail.row - stub.row).abs() + (tail.col - stub.col).abs() != 1) continue;
        paths[j].insert(0, stub);
        paths[i].clear();
        final merged = assemble();
        if (PuzzleSolver.isSolvable(merged)) {
          puzzle = merged;
          break;
        }
        paths[j].removeAt(0);
        paths[i].add(stub);
      }
    }
    return puzzle;
  }

  static Direction _opposite(Direction d) =>
      Direction.values.firstWhere((o) => o.dr == -d.dr && o.dc == -d.dc);
}
