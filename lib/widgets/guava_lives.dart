import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// A cut-guava illustration: green rind, cream inner rim, rosy flesh and seeds.
///
/// Shown [active] in full colour while a hint remains, or as a muted outline
/// once that hint has been spent.
class GuavaIcon extends StatelessWidget {
  const GuavaIcon({super.key, this.size = 28, this.active = true});

  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GuavaPainter(active: active),
    );
  }
}

/// Three guava "lives" that disappear one by one as hints are used.
///
/// Extra hint tokens beyond [slots] are shown as a small `+N` counter so a
/// bundle purchase is still visible without growing the lives row.
class GuavaHintLives extends StatelessWidget {
  const GuavaHintLives({
    super.key,
    required this.hints,
    this.unlimited = false,
    this.slots = 3,
    this.iconSize = 28,
  });

  final int hints;
  final bool unlimited;
  final int slots;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final filled = unlimited ? slots : hints.clamp(0, slots);
    final extra = unlimited ? 0 : (hints - slots).clamp(0, 999);
    final semantic = unlimited ? 'Unlimited hints' : '${hints == 1 ? '1 hint' : '$hints hints'} left';

    return Semantics(
      container: true,
      label: semantic,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < slots; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            _GuavaLife(active: i < filled, size: iconSize),
          ],
          const SizedBox(width: 9),
          if (unlimited)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.amber.withValues(alpha: 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.all_inclusive_rounded, size: 14, color: AppColors.amber),
                  const SizedBox(width: 3),
                  Text(
                    'HINTS',
                    style: AppText.display(10.5, weight: 700, color: AppColors.amber).copyWith(letterSpacing: 0.7),
                  ),
                ],
              ),
            )
          else if (extra > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
              ),
              child: Text(
                '+$extra',
                style: AppText.display(11.5, weight: 700, color: AppColors.gold),
              ),
            )
          else
            Text(
              'HINTS',
              style: AppText.body(10.5, weight: 800, color: AppColors.textMuted).copyWith(letterSpacing: 1.1),
            ),
        ],
      ),
    );
  }
}

class _GuavaLife extends StatelessWidget {
  const _GuavaLife({required this.active, required this.size});

  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _GuavaPainter(active: false)),
          AnimatedOpacity(
            opacity: active ? 1 : 0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: AnimatedScale(
              scale: active ? 1 : 0.7,
              duration: const Duration(milliseconds: 320),
              curve: active ? Curves.easeOutBack : Curves.easeInCubic,
              child: const CustomPaint(painter: _GuavaPainter(active: true)),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuavaPainter extends CustomPainter {
  const _GuavaPainter({required this.active});

  final bool active;

  static final Path _body = Path()
    ..moveTo(31, 15.5)
    ..cubicTo(40.5, 15.5, 51, 23, 51, 36.5)
    ..cubicTo(51, 48.5, 42.5, 58, 31.5, 58)
    ..cubicTo(20.5, 58, 12, 49, 12, 36.5)
    ..cubicTo(12, 24, 21.5, 15.5, 31, 15.5)
    ..close();

  static final Path _leftLeaf = Path()
    ..moveTo(31, 17)
    ..cubicTo(26, 10, 18, 6, 10.5, 8.5)
    ..cubicTo(12.5, 16, 20.5, 21, 29, 20)
    ..close();

  static final Path _rightLeaf = Path()
    ..moveTo(34, 15.5)
    ..cubicTo(39, 5, 51, 2.5, 59, 6)
    ..cubicTo(57, 15.5, 48, 22, 37, 20.5)
    ..close();

  static final Path _cutRim = Path()..addOval(Rect.fromCenter(center: const Offset(31.5, 37), width: 26.5, height: 32));

  static final Path _flesh = Path()..addOval(Rect.fromCenter(center: const Offset(31.5, 37.5), width: 20, height: 25.5));

  static const List<(double, double, double, double, double)> _seeds = [
    (25.4, 31.4, -0.52, 1.3, 2.15),
    (37.6, 31.7, 0.52, 1.3, 2.15),
    (23.8, 39.2, -0.18, 1.2, 2.0),
    (39.2, 39.6, 0.18, 1.2, 2.0),
    (27.8, 44.6, 0.62, 1.2, 2.0),
    (35.4, 44.8, -0.62, 1.2, 2.0),
    (31.6, 36.3, 0.0, 1.15, 1.85),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 64.0;
    canvas.save();
    canvas.translate((size.width - 64 * s) / 2, (size.height - 64 * s) / 2);
    canvas.scale(s);
    if (active) {
      _paintActive(canvas);
    } else {
      _paintEmpty(canvas);
    }
    canvas.restore();
  }

  void _paintActive(Canvas canvas) {
    // Soft ground shadow.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(32, 55.5), width: 36, height: 9),
      Paint()
        ..color = const Color(0xFF050318).withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.2),
    );

    // Stem and leaves sit behind the fruit.
    canvas.drawLine(
      const Offset(33.2, 17),
      const Offset(35.2, 8),
      Paint()
        ..color = const Color(0xFF6B4A2B)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    _fillLeaf(canvas, _leftLeaf, const Offset(11, 8), const Offset(30, 20), 0.85);
    _fillLeaf(canvas, _rightLeaf, const Offset(36, 4), const Offset(58, 21), 1.0);
    canvas.drawLine(
      const Offset(37, 17.6),
      const Offset(54.5, 8.4),
      Paint()
        ..color = const Color(0xFFD9FF9C).withValues(alpha: 0.8)
        ..strokeWidth = 1.05
        ..strokeCap = StrokeCap.round,
    );

    // Rind.
    final bodyBounds = Rect.fromLTWH(12, 15.5, 39, 42.5);
    canvas.drawPath(
      _body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE4F87A), Color(0xFF93D541), Color(0xFF3D8B2B)],
          stops: [0.0, 0.5, 1.0],
        ).createShader(bodyBounds),
    );
    canvas.drawPath(
      _body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.55, -0.65),
          radius: 0.72,
          colors: [Colors.white.withValues(alpha: 0.42), Colors.white.withValues(alpha: 0.0)],
        ).createShader(bodyBounds),
    );
    canvas.drawPath(
      _body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF236526),
    );

    // Cut face: cream rim + rosy flesh.
    canvas.drawPath(
      _cutRim,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFBE2), Color(0xFFF5E4A4)],
        ).createShader(_cutRim.getBounds()),
    );
    canvas.drawPath(
      _cutRim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..color = const Color(0xFF24702A),
    );
    canvas.drawPath(
      _flesh,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFA8B8), Color(0xFFFF6F8D), Color(0xFFF54B73)],
          stops: [0.0, 0.52, 1.0],
        ).createShader(_flesh.getBounds()),
    );
    canvas.drawPath(
      _flesh,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.15, -0.15),
          radius: 0.7,
          colors: [Colors.white.withValues(alpha: 0.36), Colors.white.withValues(alpha: 0.0)],
        ).createShader(_flesh.getBounds()),
    );
    canvas.drawPath(
      _flesh,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = const Color(0xFFFFE0A3).withValues(alpha: 0.85),
    );

    // Seeds.
    final seedFill = Paint()..color = const Color(0xFFFFF3B8);
    final seedShine = Paint()..color = Colors.white.withValues(alpha: 0.75);
    for (final (x, y, angle, rx, ry) in _seeds) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2), seedFill);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(-0.25, -ry * 0.3), width: rx * 0.7, height: ry * 0.72),
        seedShine,
      );
      canvas.restore();
    }

    // Specular streak along the upper-left rind.
    canvas.save();
    canvas.translate(18.2, 26.4);
    canvas.rotate(-0.62);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 7.2, height: 2.5),
      Paint()..color = Colors.white.withValues(alpha: 0.4),
    );
    canvas.restore();
  }

  void _fillLeaf(Canvas canvas, Path leaf, Offset gradientFrom, Offset gradientTo, double shine) {
    final bounds = leaf.getBounds();
    canvas.drawPath(
      leaf,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: const [Color(0xFF8BE84F), Color(0xFF2F9A3C)],
        ).createShader(bounds),
    );
    canvas.drawPath(
      leaf,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF1D6528),
    );
    canvas.drawLine(
      Offset.lerp(gradientFrom, gradientTo, 0.28)!,
      Offset.lerp(gradientFrom, gradientTo, 0.8)!,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.3 * shine)
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintEmpty(Canvas canvas) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFCFC8FF).withValues(alpha: 0.44);

    final fill = Paint()..color = Colors.white.withValues(alpha: 0.055);

    canvas.drawPath(_leftLeaf, fill);
    canvas.drawPath(_leftLeaf, line..strokeWidth = 1.35);
    canvas.drawPath(_rightLeaf, fill);
    canvas.drawPath(_rightLeaf, line..strokeWidth = 1.35);
    canvas.drawLine(const Offset(33.2, 17), const Offset(35.2, 8), line..strokeWidth = 2.3);

    canvas.drawPath(_body, fill);
    canvas.drawPath(_body, line..strokeWidth = 1.65);
    canvas.drawPath(_cutRim, fill);
    canvas.drawPath(
      _cutRim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFCFC8FF).withValues(alpha: 0.32),
    );
    canvas.drawPath(
      _flesh,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = const Color(0xFFCFC8FF).withValues(alpha: 0.22),
    );
  }

  @override
  bool shouldRepaint(covariant _GuavaPainter oldDelegate) => oldDelegate.active != active;
}
