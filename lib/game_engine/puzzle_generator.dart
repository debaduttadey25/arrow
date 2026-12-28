import 'dart:math';

import 'arrow_piece.dart';
import 'arrow_shape.dart';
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

/// Generates Arrow Escape puzzles that are solvable *by construction* and then
/// independently verified with [PuzzleSolver].
///
/// Reverse construction: arrows are placed one at a time into an empty board.
/// Each new arrow must have a completely empty ray from its head to the board
/// edge. Reading the placement order backwards therefore gives a valid removal
/// order: when an arrow was placed, every arrow that could block it was not yet
/// on the board. Candidate arrows are scored by how many already placed arrows
/// they block, which creates the blocking chains that make the puzzle fun.
///
/// Dense boards are fragile: a placement can leave the remaining empty cells
/// completely enclosed, so no further legal arrow fits. To make completion
/// reliable the generator keeps a "placeable cell" invariant — after every
/// placement at least as many empty cells must still be able to host an arrow
/// as there are arrows left to place — and finishes the last few arrows with an
/// exhaustive single-arrow lookahead that keeps that invariant true.
class PuzzleGenerator {
  const PuzzleGenerator();

  /// Number of arrow colours in every theme palette. Kept here so the engine
  /// stays independent of the Flutter theme layer.
  static const int colorPaletteSize = 6;

  /// The last [_lateLookaheadArrows] arrows are placed as singles chosen by an
  /// exhaustive lookahead over every empty cell and direction.
  static const int _lateLookaheadArrows = 8;

  /// Bonus per still-placeable cell during the lookahead phase.
  static const double _placeableBonus = 20.0;

  /// Random candidates sampled per arrow in the greedy phase.
  static const int _samples = 170;

  GeneratedLevel generate(LevelSpec spec, int seed, {int maxAttempts = 500}) {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final rng = Random((seed * 2654435761 + attempt * 40503 + 12345) & 0x7fffffff);
      final puzzle = _tryBuild(spec, rng);
      if (puzzle == null) continue;

      // Independent verification with the greedy solver (never trust the
      // construction alone).
      final solve = PuzzleSolver.solve(puzzle);
      if (!solve.solvable) continue;

      final metrics = DifficultyMetrics.of(puzzle);
      if (metrics.blockedAtStart < spec.minBlockedAtStart) continue;
      if (metrics.blockingLinks < spec.minBlockingLinks) continue;
      if (metrics.maxChainLength < spec.minChainLength) continue;

      return GeneratedLevel(
        puzzle: puzzle,
        solution: List<int>.unmodifiable(solve.order),
        metrics: metrics,
        seed: seed,
        attempts: attempt + 1,
      );
    }
    throw StateError(
      'Unable to generate a ${spec.rows}x${spec.cols} puzzle with ${spec.arrowCount} arrows '
      '(seed $seed, constraints blocked>=${spec.minBlockedAtStart}, links>=${spec.minBlockingLinks}, '
      'chain>=${spec.minChainLength})',
    );
  }

  Puzzle? _tryBuild(LevelSpec spec, Random rng) {
    final rows = spec.rows;
    final cols = spec.cols;
    final total = rows * cols;
    final masks = _RayMasks(rows, cols);
    final occupancy = List<int>.filled(total, -1); // cell index -> arrow id
    final colors = List<int>.filled(total + 1, 0); // arrow id -> color index
    final rays = <int, Set<int>>{}; // arrow id -> indices of cells in its escape ray
    final arrows = <ArrowPiece>[];
    var occLo = 0;
    var occHi = 0;

    final shapes = <ArrowShape>[];
    final weights = <int>[];
    for (final entry in spec.shapes.entries) {
      final shape = ArrowShapes.byId(entry.key);
      if (shape == null) {
        throw ArgumentError('Unknown shape "${entry.key}" in LevelSpec.shapes');
      }
      if (entry.value > 0) {
        shapes.add(shape);
        weights.add(entry.value);
      }
    }
    if (shapes.isEmpty) throw ArgumentError('LevelSpec.shapes must contain at least one shape');

    int idx(int r, int c) => r * cols + c;

    var emptyCount = total;

    for (var i = 0; i < spec.arrowCount; i++) {
      final remainingAfter = spec.arrowCount - i - 1;
      // Every arrow needs at least one cell: keep enough cells in reserve.
      if (emptyCount < remainingAfter + 1) return null;

      // Shapes that still leave one cell for every arrow placed later.
      final maxLen = emptyCount - remainingAfter;
      _Candidate? best;

      if (remainingAfter < _lateLookaheadArrows) {
        // --- Endgame lookahead: exhaustive single placement ----------------
        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < cols; c++) {
            if (occupancy[idx(r, c)] != -1) continue;
            for (final dir in Direction.values) {
              final candidate = _evaluate(
                shape: ArrowShapes.single,
                head: GridPos(r, c),
                dir: dir,
                rows: rows,
                cols: cols,
                occupancy: occupancy,
                rays: rays,
                masks: masks,
                occLo: occLo,
                occHi: occHi,
                remainingAfter: remainingAfter,
                placeableBonus: _placeableBonus,
                rng: rng,
              );
              if (candidate == null) continue;
              if (best == null || candidate.score > best.score) best = candidate;
            }
          }
        }
      } else {
        // --- Randomised sampling phase -------------------------------------
        for (var s = 0; s < _samples; s++) {
          final shape = _pickShape(shapes, weights, maxLen, rng);
          if (shape == null) break;
          final dir = Direction.values[rng.nextInt(4)];
          final head = GridPos(rng.nextInt(rows), rng.nextInt(cols));
          final candidate = _evaluate(
            shape: shape,
            head: head,
            dir: dir,
            rows: rows,
            cols: cols,
            occupancy: occupancy,
            rays: rays,
            masks: masks,
            occLo: occLo,
            occHi: occHi,
            remainingAfter: remainingAfter,
            placeableBonus: 0,
            rng: rng,
          );
          if (candidate == null) continue;
          if (best == null || candidate.score > best.score) best = candidate;
        }

        // --- Deterministic fallback: try every possible single arrow -------
        if (best == null) {
          for (var r = 0; r < rows; r++) {
            for (var c = 0; c < cols; c++) {
              if (occupancy[idx(r, c)] != -1) continue;
              for (final dir in Direction.values) {
                final candidate = _evaluate(
                  shape: ArrowShapes.single,
                  head: GridPos(r, c),
                  dir: dir,
                  rows: rows,
                  cols: cols,
                  occupancy: occupancy,
                  rays: rays,
                  masks: masks,
                  occLo: occLo,
                  occHi: occHi,
                  remainingAfter: remainingAfter,
                  placeableBonus: 0,
                  rng: rng,
                );
                if (candidate == null) continue;
                if (best == null || candidate.score > best.score) best = candidate;
              }
            }
          }
        }
      }

      if (best == null) return null;

      // --- Commit the arrow ----------------------------------------------
      final id = i + 1;
      for (final cell in best.cells) {
        occupancy[idx(cell.row, cell.col)] = id;
        emptyCount--;
      }
      occLo |= best.cellLo;
      occHi |= best.cellHi;
      rays[id] = best.ray.toSet();

      final color = _pickColor(best.cells, occupancy, colors, rows, cols, colorPaletteSize, id, rng);
      colors[id] = color;
      arrows.add(ArrowPiece(
        id: id,
        cells: best.cells,
        direction: best.dir,
        colorIndex: color,
      ));
    }

    return Puzzle(rows: rows, cols: cols, arrows: arrows);
  }

  ArrowShape? _pickShape(List<ArrowShape> shapes, List<int> weights, int maxLen, Random rng) {
    var sum = 0;
    for (var i = 0; i < shapes.length; i++) {
      if (shapes[i].length <= maxLen) sum += weights[i];
    }
    if (sum == 0) return null;
    var roll = rng.nextInt(sum);
    for (var i = 0; i < shapes.length; i++) {
      if (shapes[i].length > maxLen) continue;
      roll -= weights[i];
      if (roll < 0) return shapes[i];
    }
    return null;
  }

  _Candidate? _evaluate({
    required ArrowShape shape,
    required GridPos head,
    required Direction dir,
    required int rows,
    required int cols,
    required List<int> occupancy,
    required Map<int, Set<int>> rays,
    required _RayMasks masks,
    required int occLo,
    required int occHi,
    required int remainingAfter,
    required double placeableBonus,
    required Random rng,
  }) {
    final cells = shape.cellsFor(head, dir);
    var cellLo = 0;
    var cellHi = 0;
    for (final c in cells) {
      if (c.row < 0 || c.row >= rows || c.col < 0 || c.col >= cols) return null;
      final ci = c.row * cols + c.col;
      final bit = _RayMasks.bit(ci);
      if (ci < 64) {
        if (((occLo | cellLo) & bit) != 0) return null;
        cellLo |= bit;
      } else {
        if (((occHi | cellHi) & bit) != 0) return null;
        cellHi |= bit;
      }
      if (occupancy[ci] != -1) return null;
    }

    // The escape ray in front of the head must be completely empty.
    final headIdx = head.row * cols + head.col;
    final maskKey = headIdx * 4 + dir.index;
    final rayLo = masks.lo[maskKey];
    final rayHi = masks.hi[maskKey];
    if ((occLo & rayLo) != 0 || (occHi & rayHi) != 0) return null;
    final ray = masks.cellsOf(maskKey);

    // Score: how many already placed arrows would this new arrow block?
    var blockedArrows = 0;
    var links = 0;
    rays.forEach((arrowId, rayCells) {
      var hits = 0;
      for (final ci in rayCells) {
        final bit = _RayMasks.bit(ci);
        if (ci < 64 ? (cellLo & bit) != 0 : (cellHi & bit) != 0) hits++;
      }
      if (hits > 0) {
        blockedArrows++;
        links += hits;
      }
    });

    // Keep the board completable: enough empty cells must remain placeable
    // (some direction with a completely empty ray) for the arrows still to be
    // placed. During the endgame, prefer candidates that leave more room.
    var placeableGain = 0.0;
    if (remainingAfter > 0 || placeableBonus > 0) {
      final placeable = masks.countPlaceable(occLo | cellLo, occHi | cellHi);
      if (placeable < remainingAfter) return null;
      if (placeableBonus > 0) placeableGain = placeable * placeableBonus;
    }

    // Prefer arrows that create blockers; slightly prefer longer arrows and
    // heads that have room to breathe (looks nicer); add jitter for variety.
    final score = blockedArrows * 14.0 +
        links * 2.0 +
        cells.length * 2.5 +
        min(masks.len[maskKey], 3) * 0.6 +
        placeableGain +
        rng.nextDouble() * 7.0;

    return _Candidate(
      shape: shape,
      dir: dir,
      cells: List<GridPos>.unmodifiable(cells),
      ray: ray,
      cellLo: cellLo,
      cellHi: cellHi,
      score: score,
    );
  }

  int _pickColor(
    List<GridPos> cells,
    List<int> occupancy,
    List<int> colors,
    int rows,
    int cols,
    int colorCount,
    int arrowId,
    Random rng,
  ) {
    final pool = colorCount.clamp(1, 8);
    if (pool <= 1) return 0;
    // Tally neighbouring colours (8-neighbourhood) to avoid visually merging arrows.
    final neighbourUse = List<int>.filled(pool, 0);
    for (final c in cells) {
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          final r = c.row + dr;
          final col = c.col + dc;
          if (r < 0 || r >= rows || col < 0 || col >= cols) continue;
          final other = occupancy[r * cols + col];
          if (other > 0 && other != arrowId) {
            neighbourUse[colors[other] % pool]++;
          }
        }
      }
    }
    final minUse = neighbourUse.reduce(min);
    final choices = <int>[];
    for (var i = 0; i < pool; i++) {
      if (neighbourUse[i] == minUse) choices.add(i);
    }
    return choices[rng.nextInt(choices.length)];
  }
}

/// Bitboard pre-computation of every cell's escape ray in every direction
/// (boards are at most 9x9, so two 64-bit words cover all cells).
class _RayMasks {
  _RayMasks(this.rows, this.cols) : total = rows * cols {
    lo = List<int>.filled(total * 4, 0);
    hi = List<int>.filled(total * 4, 0);
    len = List<int>.filled(total * 4, 0);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final cell = r * cols + c;
        for (var d = 0; d < 4; d++) {
          final dir = Direction.values[d];
          var rayLo = 0;
          var rayHi = 0;
          var rayLen = 0;
          var p = GridPos(r, c).step(dir);
          while (p.row >= 0 && p.row < rows && p.col >= 0 && p.col < cols) {
            final ci = p.row * cols + p.col;
            if (ci < 64) {
              rayLo |= 1 << ci;
            } else {
              rayHi |= 1 << (ci - 64);
            }
            rayLen++;
            p = p.step(dir);
          }
          final key = cell * 4 + d;
          lo[key] = rayLo;
          hi[key] = rayHi;
          len[key] = rayLen;
        }
      }
    }
  }

  final int rows;
  final int cols;
  final int total;
  late final List<int> lo;
  late final List<int> hi;
  late final List<int> len;

  /// Bit for cell index [ci] in the two-word occupancy bitboard.
  static int bit(int ci) => ci < 64 ? 1 << ci : 1 << (ci - 64);

  /// Cell indices in the ray with pre-computed mask key.
  List<int> cellsOf(int key) {
    final result = <int>[];
    var l = lo[key];
    var h = hi[key];
    while (l != 0) {
      final b = l & -l;
      result.add(b.bitLength - 1);
      l ^= b;
    }
    while (h != 0) {
      final b = h & -h;
      result.add(64 + b.bitLength - 1);
      h ^= b;
    }
    return List<int>.unmodifiable(result);
  }

  /// Number of empty cells that can still host an arrow right now, i.e. have
  /// at least one direction whose escape ray is completely empty.
  int countPlaceable(int occLo, int occHi) {
    var count = 0;
    for (var ci = 0; ci < total; ci++) {
      final occupied = ci < 64 ? (occLo & (1 << ci)) != 0 : (occHi & (1 << (ci - 64))) != 0;
      if (occupied) continue;
      final base = ci * 4;
      for (var d = 0; d < 4; d++) {
        if ((occLo & lo[base + d]) == 0 && (occHi & hi[base + d]) == 0) {
          count++;
          break;
        }
      }
    }
    return count;
  }
}

class _Candidate {
  const _Candidate({
    required this.shape,
    required this.dir,
    required this.cells,
    required this.ray,
    required this.cellLo,
    required this.cellHi,
    required this.score,
  });

  final ArrowShape shape;
  final Direction dir;
  final List<GridPos> cells;
  final List<int> ray;
  final int cellLo;
  final int cellHi;
  final double score;
}
