/// Cardinal directions an arrow can point in and escape towards.
enum Direction {
  up(-1, 0),
  down(1, 0),
  left(0, -1),
  right(0, 1);

  const Direction(this.dr, this.dc);

  /// Row delta per step in this direction.
  final int dr;

  /// Column delta per step in this direction.
  final int dc;

  Direction get opposite => switch (this) {
        Direction.up => Direction.down,
        Direction.down => Direction.up,
        Direction.left => Direction.right,
        Direction.right => Direction.left,
      };

  /// Rotates clockwise (up -> right -> down -> left).
  Direction get clockwise => switch (this) {
        Direction.up => Direction.right,
        Direction.right => Direction.down,
        Direction.down => Direction.left,
        Direction.left => Direction.up,
      };

  /// Rotates counter-clockwise (up -> left -> down -> right).
  Direction get counterClockwise => switch (this) {
        Direction.up => Direction.left,
        Direction.left => Direction.down,
        Direction.down => Direction.right,
        Direction.right => Direction.up,
      };

  /// Angle in radians for canvas rotation, with 0 pointing right and positive
  /// angles rotating clockwise on screen (canvas y grows downwards).
  double get angleRadians => switch (this) {
        Direction.right => 0,
        Direction.down => 1.5707963267948966,
        Direction.left => 3.141592653589793,
        Direction.up => -1.5707963267948966,
      };

  static Direction parse(String value) {
    for (final d in Direction.values) {
      if (d.name == value) return d;
    }
    throw FormatException('Unknown direction "$value"');
  }
}
