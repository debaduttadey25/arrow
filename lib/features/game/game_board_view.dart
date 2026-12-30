import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/game_theme.dart';
import '../../game_engine/grid_pos.dart';
import '../../game_engine/puzzle.dart';
import 'board_fx.dart';
import 'board_geometry.dart';
import 'board_painter.dart';

/// Interactive board. Fills its bounded parent and runs a [Ticker] only while
/// [fx] has active effects, so an idle board costs no frames.
class GameBoardView extends StatefulWidget {
  const GameBoardView({
    super.key,
    required this.puzzle,
    required this.theme,
    required this.fx,
    this.hintArrowId,
    this.glossy = true,
    this.sparkles = true,
    this.errorArrowIds = const {},
    this.showGuides = false,
    this.onTapCell,
  });

  final Puzzle puzzle;
  final GameTheme theme;
  final BoardFxController fx;
  final int? hintArrowId;
  final bool glossy;
  final bool sparkles;
  final ValueChanged<GridPos>? onTapCell;
  final Set<int> errorArrowIds;
  final bool showGuides;

  @override
  State<GameBoardView> createState() => _GameBoardViewState();
}

class _GameBoardViewState extends State<GameBoardView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _base = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    widget.fx.addListener(_ensureTicking);
  }

  @override
  void didUpdateWidget(covariant GameBoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fx != widget.fx) {
      oldWidget.fx.removeListener(_ensureTicking);
      widget.fx.addListener(_ensureTicking);
    }
    _ensureTicking();
  }

  bool get _needsTicker => widget.fx.isAnimating || widget.hintArrowId != null;

  void _ensureTicking() {
    if (!mounted) return;
    if (_needsTicker && !_ticker.isActive) {
      _base = widget.fx.now;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    widget.fx.tick(_base + elapsed);
    if (!_needsTicker) _ticker.stop();
  }

  @override
  void dispose() {
    widget.fx.removeListener(_ensureTicking);
    _ticker.dispose();
    super.dispose();
  }

  /// The tapped cell, or the nearest occupied neighbour when the finger lands
  /// just beside a thin arrow.
  GridPos? _cellAt(BoardGeometry geometry, Offset local) {
    final hit = geometry.hit(local);
    if (hit != null && widget.puzzle.arrowIdAt(hit) != null) return hit;
    GridPos? nearest;
    var best = geometry.cell * 0.9;
    for (final arrow in widget.puzzle.arrows) {
      for (final cell in arrow.cells) {
        final distance = (geometry.centerOf(cell) - local).distance;
        if (distance < best) {
          best = distance;
          nearest = cell;
        }
      }
    }
    return nearest ?? hit;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final geometry = BoardGeometry.compute(size, widget.puzzle.rows, widget.puzzle.cols);
        return Semantics(
          label: 'Puzzle board, ${widget.puzzle.arrows.length} arrows remaining',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) {
              final handler = widget.onTapCell;
              if (handler == null) return;
              final cell = _cellAt(geometry, details.localPosition);
              if (cell != null) handler(cell);
            },
            child: CustomPaint(
              size: size,
              painter: GameBoardPainter(
                geometry: geometry,
                puzzle: widget.puzzle,
                theme: widget.theme,
                fx: widget.fx,
                hintArrowId: widget.hintArrowId,
                glossy: widget.glossy,
                sparkles: widget.sparkles,
                errorArrowIds: widget.errorArrowIds,
                exitDistance: MediaQuery.sizeOf(context).longestSide,
                showGuides: widget.showGuides,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Non-interactive board used for illustrations and previews. Sizes itself to
/// fit the available space while preserving the board's aspect ratio.
class StaticBoardPreview extends StatefulWidget {
  const StaticBoardPreview({
    super.key,
    required this.puzzle,
    required this.theme,
    this.hintArrowId,
    this.glossy = true,
  });

  final Puzzle puzzle;
  final GameTheme theme;
  final int? hintArrowId;
  final bool glossy;

  @override
  State<StaticBoardPreview> createState() => _StaticBoardPreviewState();
}

class _StaticBoardPreviewState extends State<StaticBoardPreview> {
  final BoardFxController _fx = BoardFxController();

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final puzzle = widget.puzzle;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (!size.isFinite) return const SizedBox.shrink();
        return CustomPaint(
          size: size,
          painter: GameBoardPainter(
            geometry: BoardGeometry.compute(size, puzzle.rows, puzzle.cols),
            puzzle: puzzle,
            theme: widget.theme,
            fx: _fx,
            hintArrowId: widget.hintArrowId,
            glossy: widget.glossy,
            sparkles: false,
          ),
          child: SizedBox.fromSize(size: size),
        );
      },
    );
  }
}
