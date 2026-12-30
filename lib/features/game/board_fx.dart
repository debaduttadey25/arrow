import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import '../../game_engine/arrow_piece.dart';

/// An arrow that is leaving the screen after escaping.
class FlyingArrow {
  FlyingArrow({
    required this.arrow,
    required this.color,
    required this.startMicros,
    required this.durationMicros,
  });

  final ArrowPiece arrow;
  final Color color;
  final int startMicros;
  final int durationMicros;
}

/// A short-lived sparkle emitted when an arrow escapes.
class SparkParticle {
  SparkParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.startMicros,
    required this.lifeMicros,
    required this.size,
    required this.color,
    required this.gravity,
    required this.drag,
  });

  /// Positions and velocities are in board cells (1 = one cell width).
  double x;
  double y;
  double vx;
  double vy;
  final int startMicros;
  final int lifeMicros;

  /// Radius in cells.
  final double size;
  final Color color;

  /// Cells / second².
  final double gravity;

  /// Fraction of velocity kept per second.
  final double drag;
}

/// A piece of celebration confetti.
class ConfettiPiece {
  ConfettiPiece({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rotation,
    required this.spin,
    required this.startMicros,
    required this.lifeMicros,
    required this.width,
    required this.height,
    required this.color,
    required this.gravity,
    required this.wobble,
  });

  double x;
  double y;
  double vx;
  double vy;
  double rotation;
  final double spin;
  final int startMicros;
  final int lifeMicros;

  /// Size in cells.
  final double width;
  final double height;
  final Color color;
  final double gravity;
  final double wobble;
}

/// Visual effects layered over the board. Geometry-agnostic: everything is
/// expressed in board cells so the painter converts to pixels each frame.
class BoardFxController extends ChangeNotifier {
  /// Monotonic effect clock. Advanced by the board's ticker.
  Duration now = Duration.zero;

  final List<FlyingArrow> flying = [];
  final List<SparkParticle> sparks = [];
  final List<ConfettiPiece> confetti = [];

  int? blockedArrowId;
  int? blockerArrowId;
  Duration? blockedAt;

  int? undoArrowId;
  Duration? undoAt;

  static const int blockShakeMicros = 460;
  static const int undoPopMicros = 380;
  static const int flyDurationMicros = 750000;

  /// Pause before each arrow of a release chain sets off.
  static const int releaseGapMicros = 180000;

  final math.Random _rng = math.Random(7);

  int get _nowMicros => now.inMicroseconds;

  double _fraction(Duration? start, int durationMicros) {
    if (start == null) return 1;
    final elapsed = _nowMicros - start.inMicroseconds;
    if (elapsed < 0) return 0;
    return (elapsed / durationMicros).clamp(0.0, 1.0);
  }

  /// Progress (0..1) of the blocked-tap shake.
  double get blockProgress => _fraction(blockedAt, blockShakeMicros);

  /// Progress (0..1) of the undo pop.
  double get undoProgress => _fraction(undoAt, undoPopMicros);

  bool get isAnimating {
    if (flying.isNotEmpty || sparks.isNotEmpty || confetti.isNotEmpty) return true;
    if (blockedAt != null && blockProgress < 1) return true;
    if (undoAt != null && undoProgress < 1) return true;
    return false;
  }

  /// True while an escape animation is still running.
  bool get hasFlying => flying.isNotEmpty;

  void tick(Duration value) {
    now = value;
    final micros = _nowMicros;
    flying.removeWhere((f) => micros - f.startMicros >= f.durationMicros);
    sparks.removeWhere((s) => micros - s.startMicros >= s.lifeMicros);
    confetti.removeWhere((c) => micros - c.startMicros >= c.lifeMicros);
    if (blockedAt != null && micros - blockedAt!.inMicroseconds >= blockShakeMicros) {
      blockedAt = null;
      blockedArrowId = null;
      blockerArrowId = null;
    }
    if (undoAt != null && micros - undoAt!.inMicroseconds >= undoPopMicros) {
      undoAt = null;
      undoArrowId = null;
    }
    notifyListeners();
  }

  /// Time until the last departing arrow is gone.
  Duration get remainingFlight {
    var end = _nowMicros;
    for (final f in flying) {
      end = math.max(end, f.startMicros + f.durationMicros);
    }
    return Duration(microseconds: end - _nowMicros);
  }

  /// Starts the exit animation (and sparkles) for an escaped arrow. A [step]
  /// above zero holds it in place first, so a chain leaves one by one.
  void spawnEscape(ArrowPiece arrow, Color color, {required bool sparkles, int step = 0}) {
    final start = _nowMicros + step * releaseGapMicros;
    flying.add(FlyingArrow(
      arrow: arrow,
      color: color,
      startMicros: start,
      durationMicros: flyDurationMicros,
    ));
    final head = arrow.head;
    final hx = head.col + 0.5;
    final hy = head.row + 0.5;
    final dx = arrow.direction.dc.toDouble();
    final dy = arrow.direction.dr.toDouble();
    final count = sparkles ? 18 : 8;
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final speed = (sparkles ? 2.2 : 1.6) + _rng.nextDouble() * (sparkles ? 4.2 : 2.8);
      final backwards = -0.6 * _rng.nextDouble();
      sparks.add(SparkParticle(
        x: hx,
        y: hy,
        vx: math.cos(angle) * speed + dx * speed * backwards * 2,
        vy: math.sin(angle) * speed + dy * speed * backwards * 2,
        startMicros: start + i * 6000,
        lifeMicros: 420000 + _rng.nextInt(360000),
        size: 0.05 + _rng.nextDouble() * 0.065,
        color: i % 4 == 0 ? const Color(0xFFBDBDBD) : color,
        gravity: 5.5,
        drag: 0.12,
      ));
    }
    if (sparkles) {
      // Extra trailing sparkles behind the escaping arrow.
      for (var i = 0; i < 8; i++) {
        sparks.add(SparkParticle(
          x: hx + dx * 0.3,
          y: hy + dy * 0.3,
          vx: -dx * (1.0 + _rng.nextDouble() * 2.0) + (_rng.nextDouble() - 0.5) * 1.4,
          vy: -dy * (1.0 + _rng.nextDouble() * 2.0) + (_rng.nextDouble() - 0.5) * 1.4,
          startMicros: start + 40000 + i * 18000,
          lifeMicros: 480000,
          size: 0.06 + _rng.nextDouble() * 0.04,
          color: const Color(0xFF777777),
          gravity: 1.5,
          drag: 0.4,
        ));
      }
    }
    notifyListeners();
  }

  /// Marks a blocked tap for the shake + blocker flash.
  void spawnBlocked(int arrowId, int? blockerId) {
    blockedArrowId = arrowId;
    blockerArrowId = blockerId;
    blockedAt = now;
    notifyListeners();
  }

  /// Marks the restored arrow for the undo pop.
  void spawnUndo(int arrowId) {
    flying.clear();
    undoArrowId = arrowId;
    undoAt = now;
    notifyListeners();
  }

  /// Celebrates a level completion with a confetti shower. [cols] is the board
  /// width in cells so confetti spans the board horizontally.
  void spawnConfetti({required int cols, required List<Color> colors}) {
    final palette = colors.isEmpty
        ? const [Color(0xFF111111), Color(0xFF777777), Color(0xFFBDBDBD)]
        : colors;
    final start = _nowMicros;
    for (var i = 0; i < 36; i++) {
      final fromLeft = i.isEven;
      final angle = (fromLeft ? -0.35 : math.pi + 0.35) + (_rng.nextDouble() - 0.5) * 1.5;
      final speed = 4.8 + _rng.nextDouble() * 7.0;
      confetti.add(ConfettiPiece(
        x: fromLeft ? -0.3 : cols + 0.3,
        y: cols * 0.35 + _rng.nextDouble() * cols * 0.5,
        vx: math.cos(angle) * speed * 0.8 + (fromLeft ? 1.5 : -1.5),
        vy: math.sin(angle) * speed - 4.0,
        rotation: _rng.nextDouble() * math.pi * 2,
        spin: (_rng.nextDouble() - 0.5) * 12,
        startMicros: start + _rng.nextInt(160000),
        lifeMicros: 1600000 + _rng.nextInt(700000),
        width: 0.10 + _rng.nextDouble() * 0.08,
        height: 0.16 + _rng.nextDouble() * 0.14,
        color: palette[_rng.nextInt(palette.length)],
        gravity: 10.5 + _rng.nextDouble() * 4,
        wobble: _rng.nextDouble() * math.pi * 2,
      ));
    }
    notifyListeners();
  }

  /// Clears everything (used on restart / leaving the screen).
  void clear() {
    flying.clear();
    sparks.clear();
    confetti.clear();
    blockedAt = null;
    blockedArrowId = null;
    blockerArrowId = null;
    undoAt = null;
    undoArrowId = null;
    notifyListeners();
  }
}
