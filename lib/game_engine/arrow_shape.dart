import 'grid_pos.dart';
import 'direction.dart';

/// Shape templates for arrows.
///
/// A shape is described in local coordinates relative to the arrow's head:
/// the first value is the distance along the arrow's pointing direction
/// (positive = in front of the head) and the second is the lateral offset
/// (positive = clockwise from the pointing direction). The head is always
/// `(0, 0)` and is the last cell in [localCells].
class ArrowShape {
  const ArrowShape(this.id, this.localCells);

  final String id;

  /// Tail -> head ordered cells in local (forward, lateral) coordinates.
  final List<GridPos> localCells;

  int get length => localCells.length;

  /// Converts the template to absolute board cells for a head at [head]
  /// pointing in [direction].
  List<GridPos> cellsFor(GridPos head, Direction direction) {
    // Forward unit vector = (direction.dr, direction.dc)
    // Lateral unit vector (clockwise) = (direction.dc, -direction.dr)
    return List<GridPos>.unmodifiable(localCells.map((p) {
      final forward = p.row;
      final lateral = p.col;
      return GridPos(
        head.row + forward * direction.dr + lateral * direction.dc,
        head.col + forward * direction.dc - lateral * direction.dr,
      );
    }));
  }

  @override
  String toString() => 'ArrowShape($id, len=$length)';
}

/// Registry of all supported arrow shapes, ordered from simplest to most complex.
abstract final class ArrowShapes {
  static const ArrowShape single = ArrowShape('single', [GridPos(0, 0)]);

  static const ArrowShape line2 = ArrowShape('line2', [GridPos(-1, 0), GridPos(0, 0)]);

  static const ArrowShape line3 = ArrowShape('line3', [GridPos(-2, 0), GridPos(-1, 0), GridPos(0, 0)]);

  static const ArrowShape line4 = ArrowShape(
    'line4',
    [GridPos(-3, 0), GridPos(-2, 0), GridPos(-1, 0), GridPos(0, 0)],
  );

  static const ArrowShape bend3Right = ArrowShape(
    'bend3r',
    [GridPos(-1, 1), GridPos(-1, 0), GridPos(0, 0)],
  );

  static const ArrowShape bend3Left = ArrowShape(
    'bend3l',
    [GridPos(-1, -1), GridPos(-1, 0), GridPos(0, 0)],
  );

  static const ArrowShape hook4Right = ArrowShape(
    'hook4r',
    [GridPos(-2, 1), GridPos(-1, 1), GridPos(-1, 0), GridPos(0, 0)],
  );

  static const ArrowShape hook4Left = ArrowShape(
    'hook4l',
    [GridPos(-2, -1), GridPos(-1, -1), GridPos(-1, 0), GridPos(0, 0)],
  );

  static const ArrowShape zig4Right = ArrowShape(
    'zig4r',
    [GridPos(-2, 1), GridPos(-2, 0), GridPos(-1, 0), GridPos(0, 0)],
  );

  static const ArrowShape zig4Left = ArrowShape(
    'zig4l',
    [GridPos(-2, -1), GridPos(-2, 0), GridPos(-1, 0), GridPos(0, 0)],
  );

  static const List<ArrowShape> all = [
    single,
    line2,
    line3,
    line4,
    bend3Right,
    bend3Left,
    hook4Right,
    hook4Left,
    zig4Right,
    zig4Left,
  ];

  static const Map<String, ArrowShape> _byId = {
    'single': single,
    'line2': line2,
    'line3': line3,
    'line4': line4,
    'bend3r': bend3Right,
    'bend3l': bend3Left,
    'hook4r': hook4Right,
    'hook4l': hook4Left,
    'zig4r': zig4Right,
    'zig4l': zig4Left,
  };

  static ArrowShape? byId(String id) => _byId[id];
}
