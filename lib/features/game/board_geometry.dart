import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import '../../game_engine/grid_pos.dart';

/// Layout of a puzzle board inside its paint area.
class BoardGeometry {
  const BoardGeometry({
    required this.origin,
    required this.cell,
    required this.rows,
    required this.cols,
  });

  /// Top-left corner of the board within the paint area.
  final Offset origin;

  /// Size of one cell in logical pixels.
  final double cell;
  final int rows;
  final int cols;

  /// Smallest edge padding kept around the board.
  static const double edgePadding = 12;

  /// On tablets the board should not grow without bound.
  static const double maxCell = 92;

  factory BoardGeometry.compute(Size size, int rows, int cols) {
    final availW = math.max(40.0, size.width - edgePadding * 2);
    final availH = math.max(40.0, size.height - edgePadding * 2);
    final cell = math.min(math.min(availW / cols, availH / rows), maxCell);
    final boardW = cell * cols;
    final boardH = cell * rows;
    return BoardGeometry(
      origin: Offset((size.width - boardW) / 2, (size.height - boardH) / 2),
      cell: cell,
      rows: rows,
      cols: cols,
    );
  }

  double get width => cell * cols;
  double get height => cell * rows;

  Rect get boardRect => Rect.fromLTWH(origin.dx, origin.dy, width, height);

  /// Center of the cell at [row], [col] in local coordinates.
  Offset center(int row, int col) => Offset(origin.dx + (col + 0.5) * cell, origin.dy + (row + 0.5) * cell);

  Offset centerOf(GridPos p) => center(p.row, p.col);

  /// Converts a local pointer position to a board cell, or null if outside.
  GridPos? hit(Offset local) {
    final col = ((local.dx - origin.dx) / cell).floor();
    final row = ((local.dy - origin.dy) / cell).floor();
    if (row < 0 || row >= rows || col < 0 || col >= cols) return null;
    return GridPos(row, col);
  }
}
