import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/game_theme.dart';
import '../../game_engine/arrow_piece.dart';
import '../../game_engine/direction.dart';
import '../../game_engine/grid_pos.dart';
import '../../game_engine/puzzle.dart';
import 'board_fx.dart';
import 'board_geometry.dart';

/// Paints the board, every arrow, and all transient effects (hint glow,
/// blocked shake, escape flight, particles, confetti).
///
/// Repaints are driven by [fx]; structural changes replace the painter via
/// [shouldRepaint].
class GameBoardPainter extends CustomPainter {
  GameBoardPainter({
    required this.geometry,
    required this.puzzle,
    required this.theme,
    required this.fx,
    this.hintArrowId,
    this.glossy = true,
    this.sparkles = true,
    this.errorArrowIds = const {},
    this.showGuides = false,
    this.exitDistance = 0,
  }) : super(repaint: fx);

  final BoardGeometry geometry;
  final Puzzle puzzle;
  final GameTheme theme;
  final BoardFxController fx;
  final int? hintArrowId;

  /// Premium: glossy highlight on arrows.
  final bool glossy;

  /// Premium: sparkle trails on escape.
  final bool sparkles;

  /// Arrows drawn in red: tapped while blocked and waiting to leave.
  final Set<int> errorArrowIds;

  /// Draws each arrow's exit line (the ruler tool).
  final bool showGuides;

  /// How far a departing arrow travels, in pixels. Use at least the screen's
  /// longest side so it is off screen wherever the board sits.
  final double exitDistance;

  static const Color _gold = Color(0xFFFFD166);
  static const Color _danger = Color(0xFFFF5D6C);

  // Crisp, folded line-arrow proportions shared by every arrow on the board.
  static const double _shaftWidth = 0.135;
  static const double _tipOffset = 0.45;
  static const double _headLength = 0.38;
  static const double _headNotch = 0.22;
  static const double _headHalfWidth = 0.28;
  static const double _singleTailOffset = 0.28;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _paintBoardSurface(canvas);
    if (showGuides) _paintGuides(canvas);

    final shakeShift = _blockedArrowShift();
    final blockPulse = fx.blockedAt == null ? 0.0 : 1.0 - fx.blockProgress;

    // 1. Static arrows.
    for (final arrow in puzzle.arrows) {
      final isBlocked = fx.blockedArrowId == arrow.id && fx.blockedAt != null;
      final isBlocker = fx.blockerArrowId == arrow.id && fx.blockedAt != null && blockPulse > 0;
      final isUndo = fx.undoArrowId == arrow.id && fx.undoAt != null;
      final isHint = hintArrowId == arrow.id;
      final isWaiting = errorArrowIds.contains(arrow.id);
      final color = isWaiting ? _danger : theme.arrowColor(arrow.colorIndex);
      if (isHint) _paintHintGlow(canvas, arrow);
      if (isUndo) {
        final t = fx.undoProgress;
        final eased = Curves.easeOutBack.transform(t);
        _paintArrow(
          canvas,
          arrow,
          color,
          scale: 0.72 + 0.28 * eased,
          shadow: false,
        );
      } else {
        _paintArrow(
          canvas,
          arrow,
          color,
          shift: isBlocked ? shakeShift : Offset.zero,
          extraGlow: isBlocker ? _danger : null,
          glowStrength: isBlocker ? blockPulse : 0.0,
        );
      }
    }

    // 2. Hint rings (drawn on top of arrows so they are clearly visible).
    if (hintArrowId != null) {
      final hintArrow = puzzle.arrowById(hintArrowId!);
      if (hintArrow != null) _paintHintRings(canvas, hintArrow);
    }

    // 3. Undo ripple.
    if (fx.undoArrowId != null && fx.undoAt != null) {
      final arrow = puzzle.arrowById(fx.undoArrowId!);
      if (arrow != null) {
        final t = fx.undoProgress;
        final center = geometry.centerOf(arrow.head);
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = geometry.cell * 0.07 * (1 - t * 0.5)
          ..color = _gold.withValues(alpha: (1 - t) * 0.7);
        canvas.drawCircle(center, geometry.cell * (0.42 + 0.65 * t), paint);
      }
    }

    // 4. Departing arrows. Unclipped, so they can run past the board all the
    // way to the screen edge.
    canvas.restore();
    for (final f in fx.flying) {
      _paintFlying(canvas, f);
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // 5. Sparkles.
    _paintSparks(canvas);

    // 6. Confetti.
    _paintConfetti(canvas);

    canvas.restore();
  }

  // --- Board ---------------------------------------------------------------------

  void _paintBoardSurface(Canvas canvas) {
    final g = geometry;
    final cell = g.cell;
    final rect = g.boardRect;
    final radius = Radius.circular(cell * 0.22);
    final rrect = RRect.fromRectAndRadius(rect, radius);

    // Drop shadow.
    canvas.drawRRect(
      rrect.shift(Offset(0, cell * 0.10)),
      Paint()
        ..color = const Color(0xFF050318).withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.22),
    );

    // Panel fill.
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.12),
          Colors.white.withValues(alpha: 0.045),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, fillPaint);

    // Cells.
    final tilePaint = Paint();
    for (var r = 0; r < g.rows; r++) {
      for (var c = 0; c < g.cols; c++) {
        final inset = cell * 0.055;
        final cellRect = Rect.fromLTWH(
          g.origin.dx + c * cell + inset,
          g.origin.dy + r * cell + inset,
          cell - inset * 2,
          cell - inset * 2,
        );
        final even = (r + c).isEven;
        tilePaint.color = Colors.white.withValues(alpha: even ? 0.075 : 0.04);
        canvas.drawRRect(
          RRect.fromRectAndRadius(cellRect, Radius.circular(cell * 0.17)),
          tilePaint,
        );
        // Tiny centre jewel dot gives the grid a crafted look.
        final dot = Paint()
          ..color = (even ? Colors.white : theme.arrowColors.first).withValues(alpha: even ? 0.18 : 0.15);
        canvas.drawCircle(cellRect.center, cell * 0.05, dot);
      }
    }

    // Border.
    canvas.drawRRect(
      rrect.deflate(0.75),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.24),
    );
  }

  void _paintGuides(Canvas canvas) {
    final g = geometry;
    final size = Size(g.origin.dx * 2 + g.width, g.origin.dy * 2 + g.height);
    final guideColor = theme.arrowColors[2 % theme.arrowColors.length];
    final paint = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = guideColor.withValues(alpha: 0.38);
    for (final arrow in puzzle.arrows) {
      final d = _dirVector(arrow.direction);
      final start = g.centerOf(arrow.head);
      final end = start + d * _exitDistance(start, d, size, 0);
      canvas.drawLine(start, end, paint);
    }
  }

  // --- Arrow drawing ---------------------------------------------------------------

  Offset _blockedArrowShift() {
    if (fx.blockedAt == null) return Offset.zero;
    final t = fx.blockProgress;
    if (t >= 1) return Offset.zero;
    final damp = 1 - t;
    return Offset(math.sin(t * math.pi * 6) * geometry.cell * 0.11 * damp, 0);
  }

  void _paintArrow(
    Canvas canvas,
    ArrowPiece arrow,
    Color color, {
    Offset shift = Offset.zero,
    double scale = 1.0,
    double opacity = 1.0,
    bool shadow = true,
    Color? extraGlow,
    double glowStrength = 0.0,
  }) {
    final g = geometry;
    final cell = g.cell;
    final headBase = g.centerOf(arrow.head) + shift;

    // Shadow silhouette.
    if (shadow && opacity > 0.5) {
      _drawArrowShape(
        canvas,
        arrow,
        ShiftedGeometry(shift + Offset(0, cell * 0.075), scale, headBase),
        color: const Color(0xFF050318),
        opacity: 0.26 * opacity,
        silhouette: true,
      );
    }

    // Optional outward glow (blocker flash).
    if (extraGlow != null && glowStrength > 0) {
      _drawGlow(canvas, arrow, extraGlow.withValues(alpha: 0.85 * glowStrength), widthBoost: 0.10);
    }

    _drawArrowShape(
      canvas,
      arrow,
      ShiftedGeometry(shift, scale, headBase),
      color: color,
      opacity: opacity,
      silhouette: false,
    );

    if (glossy && opacity > 0.5) {
      _drawGloss(canvas, arrow, shift, scale, headBase, opacity);
    }
  }

  void _drawGlow(Canvas canvas, ArrowPiece arrow, Color color, {double widthBoost = 0.12}) {
    final cell = geometry.cell;
    final shape = _arrowShape(arrow, Offset.zero, cell);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = shape.width + cell * (0.14 + widthBoost)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.14);
    canvas.drawPath(shape.stem, paint);
    canvas.drawPath(shape.head, paint);
  }

  void _drawArrowShape(
    Canvas canvas,
    ArrowPiece arrow,
    ShiftedGeometry geo, {
    required Color color,
    required double opacity,
    required bool silhouette,
  }) {
    final cell = geometry.cell;
    final shape = _arrowShape(arrow, geo.shift, cell);
    final alpha = opacity.clamp(0.0, 1.0);
    if (alpha <= 0) return;

    if (geo.scale != 1.0) {
      final pivot = geo.headCenter;
      canvas.save();
      canvas.translate(pivot.dx, pivot.dy);
      canvas.scale(geo.scale);
      canvas.translate(-pivot.dx, -pivot.dy);
    }

    final ink = silhouette ? color : color.withValues(alpha: alpha);
    final stemPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = shape.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    final headFill = Paint()
      ..style = PaintingStyle.fill
      ..color = ink;
    final headEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.035
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = ink;

    canvas.drawPath(shape.stem, stemPaint);
    canvas.drawPath(shape.head, headFill);
    canvas.drawPath(shape.head, headEdge);

    if (geo.scale != 1.0) canvas.restore();
  }

  void _drawGloss(Canvas canvas, ArrowPiece arrow, Offset shift, double scale, Offset headCenter, double opacity) {
    final cell = geometry.cell;
    final shape = _arrowShape(arrow, shift, cell);
    final light = Colors.white.withValues(alpha: 0.34 * opacity);

    if (scale != 1.0) {
      canvas.save();
      canvas.translate(headCenter.dx, headCenter.dy);
      canvas.scale(scale);
      canvas.translate(-headCenter.dx, -headCenter.dy);
    }

    canvas.drawPath(
      shape.stem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = shape.width * 0.27
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = light,
    );

    final d = _dirVector(arrow.direction);
    final perp = _perp(d);
    final glint = geometry.centerOf(arrow.head) + shift + d * (cell * 0.17) - perp * (cell * 0.055);
    canvas.drawCircle(glint, cell * 0.032, Paint()..color = light);

    if (scale != 1.0) canvas.restore();
  }

  // --- Hint ---------------------------------------------------------------------------

  void _paintHintGlow(Canvas canvas, ArrowPiece arrow) {
    final t = fx.now.inMicroseconds / 1e6;
    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2 * 1.15);
    _drawGlow(
      canvas,
      arrow,
      _gold.withValues(alpha: 0.50 + 0.32 * pulse),
      widthBoost: 0.11 + 0.11 * pulse,
    );
  }

  void _paintHintRings(Canvas canvas, ArrowPiece arrow) {
    final cell = geometry.cell;
    final center = geometry.centerOf(arrow.head);
    final t = fx.now.inMicroseconds / 1e6;
    for (var i = 0; i < 2; i++) {
      final p = ((t * 0.95) + i * 0.5) % 1.0;
      final radius = cell * (0.42 + 0.68 * p);
      final alpha = (1 - p) * 0.75;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.07 * (1 - p * 0.5)
          ..color = _gold.withValues(alpha: alpha),
      );
    }
  }

  // --- Flying arrows ---------------------------------------------------------------------

  /// Draws a departing arrow slithering along its own bends and then straight
  /// ahead. Before its start time it rests in place, still red.
  void _paintFlying(Canvas canvas, FlyingArrow f) {
    final age = (fx.now.inMicroseconds - f.startMicros) / f.durationMicros;
    if (age >= 1) return;
    final cell = geometry.cell;
    final d = _dirVector(f.arrow.direction);
    final headBase = geometry.centerOf(f.arrow.head);
    final points = [for (final p in f.arrow.cells) geometry.centerOf(p)];
    if (points.length == 1) points.insert(0, headBase - d * (cell * 0.30));

    var bodyLength = 0.0;
    for (var i = 1; i < points.length; i++) {
      bodyLength += (points[i] - points[i - 1]).distance;
    }
    final travel = age <= 0 ? 0.0 : math.pow(age, 1.7) * (exitDistance + bodyLength + cell);

    final track = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      track.lineTo(p.dx, p.dy);
    }
    final end = headBase + d * (travel + cell);
    track.lineTo(end.dx, end.dy);
    final notchAhead = cell * (0.45 - 0.22);
    final stem = track.computeMetrics().first.extractPath(travel, travel + bodyLength + notchAhead);

    final color = age < 0 ? _danger : f.color;
    final headCenter = headBase + d * travel;
    final tip = headCenter + d * (cell * 0.45);
    final notch = headCenter + d * (cell * 0.22);
    final wings = tip - d * (cell * 0.38);
    final perp = _perp(d);
    final left = wings + perp * (cell * 0.28);
    final right = wings - perp * (cell * 0.28);
    final head = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(left.dx, left.dy)
      ..lineTo(notch.dx, notch.dy)
      ..lineTo(right.dx, right.dy)
      ..close();
    final width = cell * 0.135;

    // Soft shadow under the moving arrow.
    canvas.save();
    canvas.translate(0, cell * 0.075);
    canvas.drawPath(
      stem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF050318).withValues(alpha: 0.20),
    );
    canvas.drawPath(head, Paint()..color = const Color(0xFF050318).withValues(alpha: 0.20));
    canvas.restore();

    canvas.drawPath(
      stem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    canvas.drawPath(head, Paint()..color = color);
    canvas.drawPath(
      head,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.035
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  double _exitDistance(Offset p, Offset d, Size size, double margin) {
    final double tx = d.dx > 0 ? (size.width + margin - p.dx) / d.dx : (d.dx < 0 ? (-margin - p.dx) / d.dx : double.infinity);
    final double ty = d.dy > 0 ? (size.height + margin - p.dy) / d.dy : (d.dy < 0 ? (-margin - p.dy) / d.dy : double.infinity);
    return math.min(tx, ty);
  }

  // --- Particles ---------------------------------------------------------------------------

  void _paintSparks(Canvas canvas) {
    final cell = geometry.cell;
    final nowMicros = fx.now.inMicroseconds;
    for (final s in fx.sparks) {
      final elapsed = nowMicros - s.startMicros;
      if (elapsed < 0 || elapsed >= s.lifeMicros) continue;
      final t = elapsed / 1e6;
      final age = elapsed / s.lifeMicros;
      // Simple drag approximation keeps the motion lively without state.
      final drag = 1 / (1 + s.drag * t * 4);
      final x = s.x + s.vx * t * drag;
      final y = s.y + s.vy * t * drag + 0.5 * s.gravity * t * t;
      final radius = s.size * cell * (1 - age * 0.55);
      final alpha = math.pow(1 - age, 1.4).toDouble();
      final pos = Offset(geometry.origin.dx + x * cell, geometry.origin.dy + y * cell);
      canvas.drawCircle(pos, radius, Paint()..color = s.color.withValues(alpha: alpha));
      if (radius > cell * 0.055) {
        canvas.drawCircle(
          pos,
          radius * 1.9,
          Paint()
            ..color = s.color.withValues(alpha: alpha * 0.22)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 1.2),
        );
      }
    }
  }

  void _paintConfetti(Canvas canvas) {
    final cell = geometry.cell;
    final nowMicros = fx.now.inMicroseconds;
    for (final c in fx.confetti) {
      final elapsed = nowMicros - c.startMicros;
      if (elapsed < 0 || elapsed >= c.lifeMicros) continue;
      final t = elapsed / 1e6;
      final age = elapsed / c.lifeMicros;
      final x = c.x + c.vx * t + 0.35 * math.sin(t * 5.5 + c.wobble);
      final y = c.y + c.vy * t + 0.5 * c.gravity * t * t;
      final rotation = c.rotation + c.spin * t;
      final alpha = age < 0.78 ? 1.0 : (1 - (age - 0.78) / 0.22).clamp(0.0, 1.0);
      final flip = 0.35 + 0.65 * math.cos(t * 7 + c.wobble).abs();
      final pos = Offset(geometry.origin.dx + x * cell, geometry.origin.dy + y * cell);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(rotation);
      final rect = Rect.fromCenter(center: Offset.zero, width: c.width * cell, height: c.height * cell * flip);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.035)),
        Paint()..color = c.color.withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  // --- Geometry helpers --------------------------------------------------------------------

  static Offset _dirVector(Direction direction) => Offset(direction.dc.toDouble(), direction.dr.toDouble());

  static Offset _perp(Offset d) => Offset(-d.dy, d.dx);

  /// Builds the crisp stroke stem (with a filled dart tip) of one arrow.
  ///
  /// The stem follows every cell centre tail → head so bends stay pinned to
  /// the grid. Single-cell arrows grow a short tail behind their centre so
  /// they still read as a proper arrow rather than a floating triangle.
  _ArrowShape _arrowShape(ArrowPiece arrow, Offset shift, double cell) {
    final centers = [for (final p in arrow.cells) geometry.centerOf(p) + shift];
    final headCenter = centers.last;
    final d = _dirVector(arrow.direction);
    final perp = _perp(d);
    final tip = headCenter + d * (cell * _tipOffset);
    final notch = headCenter + d * (cell * _headNotch);
    final wings = tip - d * (cell * _headLength);
    final left = wings + perp * (cell * _headHalfWidth);
    final right = wings - perp * (cell * _headHalfWidth);

    final head = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(left.dx, left.dy)
      ..lineTo(notch.dx, notch.dy)
      ..lineTo(right.dx, right.dy)
      ..close();

    final stem = Path();
    if (centers.length == 1) {
      final tail = headCenter - d * (cell * _singleTailOffset);
      stem.moveTo(tail.dx, tail.dy);
    } else {
      stem.moveTo(centers.first.dx, centers.first.dy);
      for (var i = 1; i < centers.length; i++) {
        stem.lineTo(centers[i].dx, centers[i].dy);
      }
    }
    stem.lineTo(notch.dx, notch.dy);

    return _ArrowShape(stem: stem, head: head, width: cell * _shaftWidth);
  }

  @override
  bool shouldRepaint(covariant GameBoardPainter oldDelegate) =>
      oldDelegate.puzzle != puzzle ||
      oldDelegate.theme != theme ||
      oldDelegate.hintArrowId != hintArrowId ||
      oldDelegate.glossy != glossy ||
      oldDelegate.sparkles != sparkles ||
      !setEquals(oldDelegate.errorArrowIds, errorArrowIds) ||
      oldDelegate.showGuides != showGuides ||
      oldDelegate.exitDistance != exitDistance ||
      oldDelegate.fx != fx ||
      oldDelegate.geometry.cell != geometry.cell ||
      oldDelegate.geometry.origin != geometry.origin ||
      oldDelegate.geometry.rows != geometry.rows ||
      oldDelegate.geometry.cols != geometry.cols;
}

/// Transform applied to an arrow silhouette at draw time.
class ShiftedGeometry {
  const ShiftedGeometry(this.shift, this.scale, this.headCenter);
  final Offset shift;
  final double scale;
  final Offset headCenter;
}

/// Ready-to-draw stem and arrowhead for one arrow.
class _ArrowShape {
  const _ArrowShape({required this.stem, required this.head, required this.width});
  final Path stem;
  final Path head;
  final double width;
}

/// Entry point for drawing a single arrow on an arbitrary canvas. Used by
/// onboarding / shop illustrations outside the live board.
void paintArrowGlyph(
  Canvas canvas, {
  required Offset center,
  required double cell,
  required Direction direction,
  required Color color,
  bool glossy = true,
}) {
  final painter = GameBoardPainter(
    geometry: BoardGeometry(origin: center - Offset(cell / 2, cell / 2), cell: cell, rows: 1, cols: 1),
    puzzle: Puzzle.empty(rows: 1, cols: 1),
    theme: GameThemes.midnight,
    fx: BoardFxController(),
  );
  final arrow = ArrowPiece(id: 0, cells: const [GridPos(0, 0)], direction: direction, colorIndex: 0);
  painter._paintArrow(canvas, arrow, color, shadow: false);
  if (glossy) {
    // Gloss already applied inside _paintArrow.
  }
}
