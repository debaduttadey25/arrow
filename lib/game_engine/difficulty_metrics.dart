import 'puzzle.dart';

/// Difficulty measurements for a puzzle, used for catalog metadata, tuning and
/// the in-game difficulty label.
class DifficultyMetrics {
  const DifficultyMetrics({
    required this.arrowCount,
    required this.freeAtStart,
    required this.blockedAtStart,
    required this.blockingLinks,
    required this.maxChainLength,
    required this.density,
  });

  final int arrowCount;

  /// Arrows that can escape immediately on a fresh board.
  final int freeAtStart;

  /// Arrows blocked on a fresh board (`arrowCount - freeAtStart`).
  final int blockedAtStart;

  /// Number of (blocked arrow, blocking arrow) pairs on the fresh board.
  final int blockingLinks;

  /// Length (in arrows) of the longest dependency chain that has to be
  /// unwound before every arrow can escape. 1 means everything is free.
  final int maxChainLength;

  /// Fraction of board cells covered by arrows.
  final double density;

  /// Heuristic 1..5 rating derived from the measurements.
  int get grade {
    final score = blockedAtStart * 1.0 +
        blockingLinks * 0.9 +
        (maxChainLength - 1) * 2.0 +
        arrowCount * 0.25;
    if (score < 3) return 1;
    if (score < 9) return 2;
    if (score < 18) return 3;
    if (score < 32) return 4;
    return 5;
  }

  factory DifficultyMetrics.of(Puzzle puzzle) {
    final depth = <int, int>{};
    final visiting = <int>{};

    int depthOf(int id) {
      final cached = depth[id];
      if (cached != null) return cached;
      if (!visiting.add(id)) return 1; // defensive: cyclic (unsolvable) board
      final arrow = puzzle.arrowById(id)!;
      var best = 1;
      for (final blockerId in puzzle.blockersOf(arrow)) {
        final d = 1 + depthOf(blockerId);
        if (d > best) best = d;
      }
      visiting.remove(id);
      depth[id] = best;
      return best;
    }

    var links = 0;
    var free = 0;
    var maxChain = 0;
    for (final arrow in puzzle.arrows) {
      final blockers = puzzle.blockersOf(arrow);
      links += blockers.length;
      if (blockers.isEmpty) free++;
      final d = depthOf(arrow.id);
      if (d > maxChain) maxChain = d;
    }
    return DifficultyMetrics(
      arrowCount: puzzle.arrows.length,
      freeAtStart: free,
      blockedAtStart: puzzle.arrows.length - free,
      blockingLinks: links,
      maxChainLength: maxChain,
      density: double.parse(puzzle.density.toStringAsFixed(3)),
    );
  }

  Map<String, dynamic> toJson() => {
        'arrows': arrowCount,
        'free': freeAtStart,
        'blocked': blockedAtStart,
        'links': blockingLinks,
        'chain': maxChainLength,
        'density': density,
      };

  factory DifficultyMetrics.fromJson(Map<String, dynamic> json) => DifficultyMetrics(
        arrowCount: json['arrows'] as int? ?? 0,
        freeAtStart: json['free'] as int? ?? 0,
        blockedAtStart: json['blocked'] as int? ?? 0,
        blockingLinks: json['links'] as int? ?? 0,
        maxChainLength: json['chain'] as int? ?? 1,
        density: (json['density'] as num? ?? 0).toDouble(),
      );

  @override
  String toString() =>
      'DifficultyMetrics(arrows: $arrowCount, free: $freeAtStart, links: $blockingLinks, chain: $maxChainLength, density: $density)';
}
