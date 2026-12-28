import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/game_theme.dart';
import '../state/providers.dart';
import 'banner_ad_slot.dart';

/// Animated-feeling gradient backdrop shared by every screen. Draws soft
/// theme-coloured glows and a quiet geometric pattern behind [child].
class ThemedBackground extends StatelessWidget {
  const ThemedBackground({
    super.key,
    required this.child,
    required this.theme,
    this.pattern = true,
  });

  final Widget child;
  final GameTheme theme;
  final bool pattern;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: theme.backgroundGradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -120,
            right: -100,
            child: _GlowOrb(size: 380, color: theme.glow),
          ),
          Positioned(
            bottom: -140,
            left: -120,
            child: _GlowOrb(size: 420, color: theme.glow.withValues(alpha: theme.glow.a * 0.8)),
          ),
          Positioned(
            top: 180,
            left: -90,
            child: _GlowOrb(size: 240, color: theme.arrowColors.last.withValues(alpha: 0.16)),
          ),
          if (pattern)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _PatternPainter(color: theme.cellDot.withValues(alpha: math.min(1, theme.cellDot.a * 3.2)))),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
            stops: const [0.0, 1.0],
          ),
        ),
      ),
    );
  }
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 46.0;
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final fill = Paint()..color = color.withValues(alpha: color.a * 0.6);
    var row = 0;
    for (var y = 24.0; y < size.height; y += spacing) {
      final offset = row.isEven ? 0.0 : spacing / 2;
      var col = 0;
      for (var x = 12.0 + offset; x < size.width; x += spacing) {
        final kind = (row * 7 + col * 3) % 5;
        if (kind == 0) {
          // Small plus sign.
          canvas.drawLine(Offset(x - 4, y), Offset(x + 4, y), stroke);
          canvas.drawLine(Offset(x, y - 4), Offset(x, y + 4), stroke);
        } else if (kind == 1) {
          canvas.drawCircle(Offset(x, y), 2.2, fill);
        } else if (kind == 3) {
          // Tiny chevron pointing up-right.
          canvas.drawLine(Offset(x - 3, y + 3), Offset(x, y), stroke);
          canvas.drawLine(Offset(x, y), Offset(x + 3, y + 3), stroke);
        }
        col++;
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter oldDelegate) => oldDelegate.color != color;
}

/// Scaffold used by every non-gameplay screen: themed background, safe area,
/// optional bottom bar and a banner ad slot (hidden for premium players and
/// never used on gameplay screens).
class ThemedScaffold extends ConsumerWidget {
  const ThemedScaffold({
    super.key,
    required this.body,
    this.showBanner = true,
    this.bottom,
  });

  final Widget body;
  final bool showBanner;
  final Widget? bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(activeThemeProvider);
    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: ThemedBackground(
        theme: theme,
        child: Column(
          children: [
            Expanded(child: SafeArea(bottom: false, child: body)),
            if (bottom != null || showBanner)
              SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ?bottom,
                    if (showBanner) const BannerAdSlot(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
