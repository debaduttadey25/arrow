/// Silhouette the arrows of a board are packed into.
enum BoardShape {
  square,
  diamond,
  circle,
  plus,
  heart,
  triangle,
  hexagon,
  ring;

  /// Whether cell ([row], [col]) of a [rows] x [cols] board is part of the shape.
  bool contains(int row, int col, int rows, int cols) {
    final x = (col + 0.5) / cols * 2 - 1;
    final y = (row + 0.5) / rows * 2 - 1;
    final ax = x.abs();
    final ay = y.abs();
    switch (this) {
      case BoardShape.square:
        return true;
      case BoardShape.diamond:
        return ax + ay <= 1.08;
      case BoardShape.circle:
        return x * x + y * y <= 1.08;
      case BoardShape.plus:
        return ax <= 0.4 || ay <= 0.4;
      case BoardShape.heart:
        final hx = x * 1.18;
        final hy = 0.18 - y * 1.18;
        final k = hx * hx + hy * hy - 1;
        return k * k * k - hx * hx * hy * hy * hy <= 0.02;
      case BoardShape.triangle:
        return ax <= (y + 1) / 2 + 0.08;
      case BoardShape.hexagon:
        return ax * 1.15 + ay * 0.6 <= 1.2;
      case BoardShape.ring:
        final d = x * x + y * y;
        return d >= 0.14 && d <= 1.1;
    }
  }
}

/// Parameters describing the kind of puzzle a generator should build.
class LevelSpec {
  const LevelSpec({
    required this.rows,
    required this.cols,
    this.shape = BoardShape.square,
    this.maxArrowLength = 6,
  })  : assert(rows > 0 && cols > 0),
        assert(maxArrowLength >= 2);

  final int rows;
  final int cols;
  final BoardShape shape;

  /// Longest arrow, in cells, before leftover gaps are absorbed into tails.
  final int maxArrowLength;
}
