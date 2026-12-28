import 'arrow_piece.dart';
import 'grid_pos.dart';

/// Immutable snapshot of an Arrow Escape board.
///
/// An arrow can escape when every cell between its head and the board edge in
/// the direction it points is empty. Removing arrows only ever frees cells, so
/// a solvable board never becomes unsolvable after a legal move.
class Puzzle {
  Puzzle({
    required this.rows,
    required this.cols,
    required List<ArrowPiece> arrows,
  }) : arrows = List<ArrowPiece>.unmodifiable(
          [...arrows]..sort((a, b) => a.id.compareTo(b.id)),
        ) {
    if (rows <= 0 || cols <= 0) {
      throw ArgumentError('Puzzle dimensions must be positive (got ${rows}x$cols)');
    }
    final seenIds = <int>{};
    for (final arrow in this.arrows) {
      if (!seenIds.add(arrow.id)) {
        throw ArgumentError('Duplicate arrow id ${arrow.id}');
      }
      for (final cell in arrow.cells) {
        if (!inBounds(cell)) {
          throw ArgumentError('Arrow ${arrow.id} has out-of-bounds cell $cell on ${rows}x$cols board');
        }
        final existing = _occupancy[cell];
        if (existing != null) {
          throw ArgumentError('Cell $cell is occupied by both arrow $existing and arrow ${arrow.id}');
        }
        _occupancy[cell] = arrow.id;
      }
    }
    for (final arrow in this.arrows) {
      _byId[arrow.id] = arrow;
    }
  }

  static Puzzle empty({required int rows, required int cols}) => Puzzle(rows: rows, cols: cols, arrows: const []);

  final int rows;
  final int cols;

  /// All arrows on the board, sorted by id.
  final List<ArrowPiece> arrows;

  final Map<GridPos, int> _occupancy = {};
  final Map<int, ArrowPiece> _byId = {};

  int get totalCells => rows * cols;

  int get occupiedCells {
    var count = 0;
    for (final arrow in arrows) {
      count += arrow.length;
    }
    return count;
  }

  double get density => occupiedCells / totalCells;

  bool get isEmpty => arrows.isEmpty;

  bool inBounds(GridPos p) => p.row >= 0 && p.row < rows && p.col >= 0 && p.col < cols;

  /// The id of the arrow occupying [p], if any.
  int? arrowIdAt(GridPos p) => _occupancy[p];

  ArrowPiece? arrowAt(GridPos p) {
    final id = _occupancy[p];
    return id == null ? null : _byId[id];
  }

  ArrowPiece? arrowById(int id) => _byId[id];

  /// Cells strictly in front of the arrow's head, ordered from nearest to the
  /// board edge. These are the cells the arrow must travel through to escape.
  List<GridPos> escapePath(ArrowPiece arrow) {
    final path = <GridPos>[];
    var cursor = arrow.head.step(arrow.direction);
    while (inBounds(cursor)) {
      path.add(cursor);
      cursor = cursor.step(arrow.direction);
    }
    return path;
  }

  /// Id of the first arrow blocking [arrow]'s escape path, or null if the
  /// arrow is free to escape right now.
  int? firstBlocker(ArrowPiece arrow) {
    var cursor = arrow.head.step(arrow.direction);
    while (inBounds(cursor)) {
      final id = _occupancy[cursor];
      if (id != null) return id;
      cursor = cursor.step(arrow.direction);
    }
    return null;
  }

  /// Every distinct arrow id standing on [arrow]'s escape path.
  List<int> blockersOf(ArrowPiece arrow) {
    final ids = <int>[];
    var cursor = arrow.head.step(arrow.direction);
    while (inBounds(cursor)) {
      final id = _occupancy[cursor];
      if (id != null && !ids.contains(id)) ids.add(id);
      cursor = cursor.step(arrow.direction);
    }
    return ids;
  }

  bool isArrowFree(ArrowPiece arrow) => firstBlocker(arrow) == null;

  /// Whether the arrow with [id] can escape right now.
  bool isFree(int id) {
    final arrow = _byId[id];
    return arrow != null && firstBlocker(arrow) == null;
  }

  /// Ids of all arrows that can escape right now, sorted ascending.
  Set<int> freeArrowIds() {
    final result = <int>{};
    for (final arrow in arrows) {
      if (firstBlocker(arrow) == null) result.add(arrow.id);
    }
    return result;
  }

  /// Returns a new puzzle without the arrow with [id].
  Puzzle withoutArrow(int id) {
    if (!_byId.containsKey(id)) return this;
    return Puzzle(
      rows: rows,
      cols: cols,
      arrows: arrows.where((a) => a.id != id).toList(growable: false),
    );
  }

  /// Returns a new puzzle without any of [ids].
  Puzzle withoutIds(Set<int> ids) {
    if (ids.isEmpty) return this;
    return Puzzle(
      rows: rows,
      cols: cols,
      arrows: arrows.where((a) => !ids.contains(a.id)).toList(growable: false),
    );
  }

  /// Returns a new puzzle with [arrow] added. Throws if it overlaps or falls
  /// outside the board.
  Puzzle withArrow(ArrowPiece arrow) => Puzzle(rows: rows, cols: cols, arrows: [...arrows, arrow]);

  /// Validates board consistency and every arrow's shape. Returns a list of
  /// human readable problems (empty when valid).
  List<String> validate() {
    final problems = <String>[];
    final seenCells = <GridPos>{};
    final seenIds = <int>{};
    for (final arrow in arrows) {
      if (!seenIds.add(arrow.id)) problems.add('Duplicate arrow id ${arrow.id}');
      if (!arrow.isWellFormed) {
        problems.add('Arrow ${arrow.id} has a malformed shape ${arrow.cells}');
      }
      for (final cell in arrow.cells) {
        if (!inBounds(cell)) {
          problems.add('Arrow ${arrow.id} leaves the board at $cell');
        }
        if (!seenCells.add(cell)) {
          problems.add('Cell $cell is occupied more than once');
        }
      }
    }
    return problems;
  }

  Map<String, dynamic> toJson() => {
        'rows': rows,
        'cols': cols,
        'arrows': [for (final a in arrows) a.toJson()],
      };

  static Puzzle fromJson(Map<String, dynamic> json) => Puzzle(
        rows: json['rows'] as int,
        cols: json['cols'] as int,
        arrows: [
          for (final a in (json['arrows'] as List<dynamic>)) ArrowPiece.fromJson(a as Map<String, dynamic>),
        ],
      );

  @override
  String toString() => 'Puzzle(${rows}x$cols, ${arrows.length} arrows)';
}
