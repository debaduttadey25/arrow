import 'package:meta/meta.dart';

import 'direction.dart';

/// An immutable integer cell coordinate on the puzzle board.
@immutable
class GridPos {
  const GridPos(this.row, this.col);

  final int row;
  final int col;

  /// Returns a new position moved [steps] cells in [direction].
  GridPos step(Direction direction, [int steps = 1]) =>
      GridPos(row + direction.dr * steps, col + direction.dc * steps);

  GridPos operator +(GridPos other) => GridPos(row + other.row, col + other.col);

  GridPos operator -(GridPos other) => GridPos(row - other.row, col - other.col);

  @override
  bool operator ==(Object other) => other is GridPos && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '($row,$col)';
}
