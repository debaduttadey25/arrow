import 'package:meta/meta.dart';

import 'direction.dart';
import 'grid_pos.dart';

/// A single arrow on the board.
///
/// [cells] are ordered tail -> head. The last entry is the head and is the cell
/// the arrow escapes from. [direction] is the direction the whole arrow travels
/// when it escapes.
@immutable
class ArrowPiece {
  ArrowPiece({
    required this.id,
    required List<GridPos> cells,
    required this.direction,
    required this.colorIndex,
  })  : cells = List<GridPos>.unmodifiable(cells),
        assert(cells.isNotEmpty, 'An arrow needs at least a head cell');

  final int id;
  final List<GridPos> cells;
  final Direction direction;

  /// Index into the active theme's arrow palette.
  final int colorIndex;

  GridPos get head => cells.last;

  List<GridPos> get body => cells.sublist(0, cells.length - 1);

  int get length => cells.length;

  bool occupies(GridPos pos) => cells.contains(pos);

  /// Structural validation used by tests and the level catalog loader.
  bool get isWellFormed {
    final seen = <GridPos>{};
    for (final c in cells) {
      if (!seen.add(c)) return false;
    }
    for (var i = 1; i < cells.length; i++) {
      final a = cells[i - 1];
      final b = cells[i];
      final manhattan = (a.row - b.row).abs() + (a.col - b.col).abs();
      if (manhattan != 1) return false;
    }
    return true;
  }

  ArrowPiece copyWith({int? colorIndex}) => ArrowPiece(
        id: id,
        cells: cells,
        direction: direction,
        colorIndex: colorIndex ?? this.colorIndex,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'd': direction.name,
        'c': colorIndex,
        'cells': [
          for (final c in cells) [c.row, c.col],
        ],
      };

  static ArrowPiece fromJson(Map<String, dynamic> json) {
    final rawCells = (json['cells'] as List<dynamic>).cast<List<dynamic>>();
    return ArrowPiece(
      id: json['id'] as int,
      direction: Direction.parse(json['d'] as String),
      colorIndex: json['c'] as int? ?? 0,
      cells: [
        for (final c in rawCells) GridPos(c[0] as int, c[1] as int),
      ],
    );
  }

  @override
  String toString() => 'Arrow#$id(${direction.name}, ${cells.join('→')})';
}
