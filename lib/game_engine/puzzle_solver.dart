import 'puzzle.dart';

/// Result of running the greedy solver on a puzzle.
class SolveResult {
  const SolveResult({
    required this.solvable,
    required this.order,
    required this.stuckArrowIds,
  });

  /// True when every arrow can be removed.
  final bool solvable;

  /// A valid removal order (arrow ids). Has length `puzzle.arrows.length` when
  /// [solvable] is true.
  final List<int> order;

  /// Arrows that could not be removed (empty when [solvable] is true).
  final List<int> stuckArrowIds;
}

/// Exact solvability checker for Arrow Escape boards.
///
/// Removing an arrow can only empty cells, never occupy them, so the set of
/// escapable arrows can only grow as the board empties. Therefore a board is
/// solvable if and only if repeatedly removing *any* currently free arrow
/// clears the board. This makes the greedy check both sound and complete, and
/// means solvable boards can never dead-end for the player.
abstract final class PuzzleSolver {
  static SolveResult solve(Puzzle puzzle) {
    var current = puzzle;
    final order = <int>[];
    while (current.arrows.isNotEmpty) {
      final free = current.freeArrowIds();
      if (free.isEmpty) break;
      // Deterministic: always take the lowest free id.
      final next = free.reduce((a, b) => a < b ? a : b);
      order.add(next);
      current = current.withoutArrow(next);
    }
    return SolveResult(
      solvable: current.arrows.isEmpty,
      order: List<int>.unmodifiable(order),
      stuckArrowIds: List<int>.unmodifiable(current.arrows.map((a) => a.id)),
    );
  }

  static bool isSolvable(Puzzle puzzle) => solve(puzzle).solvable;

  /// Verifies that [order] is a valid complete solution for [puzzle].
  static bool isValidSolution(Puzzle puzzle, List<int> order) {
    if (order.length != puzzle.arrows.length) return false;
    if (order.toSet().length != order.length) return false;
    var current = puzzle;
    for (final id in order) {
      final arrow = current.arrowById(id);
      if (arrow == null) return false;
      if (!current.isArrowFree(arrow)) return false;
      current = current.withoutArrow(id);
    }
    return current.isEmpty;
  }
}
