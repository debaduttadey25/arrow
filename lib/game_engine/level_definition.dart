import 'arrow_piece.dart';
import 'difficulty_metrics.dart';
import 'puzzle.dart';

/// A shipped level from the campaign catalog (`assets/levels/levels.json`).
class LevelDefinition {
  LevelDefinition({
    required this.id,
    required this.rows,
    required this.cols,
    required this.difficulty,
    required this.isPremium,
    required List<ArrowPiece> arrows,
    required this.metrics,
    this.seed,
  }) : arrows = List<ArrowPiece>.unmodifiable(arrows) {
    puzzle = Puzzle(rows: rows, cols: cols, arrows: this.arrows);
  }

  final int id;
  final int rows;
  final int cols;

  /// 1..5 difficulty tier.
  final int difficulty;
  final bool isPremium;
  final List<ArrowPiece> arrows;
  final DifficultyMetrics metrics;
  final int? seed;

  /// Cached immutable puzzle snapshot.
  late final Puzzle puzzle;

  int get arrowCount => arrows.length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'rows': rows,
        'cols': cols,
        'difficulty': difficulty,
        'premium': isPremium,
        if (seed != null) 'seed': seed,
        'metrics': metrics.toJson(),
        'arrows': [for (final a in arrows) a.toJson()],
      };

  factory LevelDefinition.fromJson(Map<String, dynamic> json) => LevelDefinition(
        id: json['id'] as int,
        rows: json['rows'] as int,
        cols: json['cols'] as int,
        difficulty: json['difficulty'] as int? ?? 1,
        isPremium: json['premium'] as bool? ?? false,
        seed: json['seed'] as int?,
        metrics: DifficultyMetrics.fromJson((json['metrics'] as Map?)?.cast<String, dynamic>() ?? const {}),
        arrows: [
          for (final a in (json['arrows'] as List<dynamic>)) ArrowPiece.fromJson(a as Map<String, dynamic>),
        ],
      );
}
