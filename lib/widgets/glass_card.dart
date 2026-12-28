import 'package:material_ui/material_ui.dart';

/// Frosted rounded panel used for cards and dialogs across the app.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 24,
    this.onTap,
    this.gradient,
    this.borderColor,
    this.color,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? borderColor;
  final Color? color;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: gradient ??
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color ?? const Color(0x26FFFFFF), const Color(0x14FFFFFF)],
            ),
        border: Border.all(color: borderColor ?? const Color(0x33FFFFFF), width: 1.2),
        boxShadow: shadow
            ? const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))]
            : null,
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return decorated;
    return ClipRRect(
      borderRadius: borderRadius,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, splashColor: Colors.white12, highlightColor: Colors.white10, child: decorated),
      ),
    );
  }
}
