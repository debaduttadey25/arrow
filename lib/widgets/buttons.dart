import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Tactile press animation shared by all custom buttons.
class _PressScale extends StatefulWidget {
  const _PressScale({required this.child, required this.onTap, required this.enabled});
  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: widget.enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.enabled ? widget.onTap : null,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Big gradient call-to-action button.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.gradient = AppColors.primaryGradient,
    this.foreground = const Color(0xFF2B1600),
    this.height = 56,
    this.expand = true,
    this.busy = false,
    this.trailing,
    this.radius = 18,
    this.fontSize = 17,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Gradient gradient;
  final Color foreground;
  final double height;
  final bool expand;
  final bool busy;
  final Widget? trailing;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final content = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        gradient: enabled ? gradient : const LinearGradient(colors: [Color(0xFF4A4478), Color(0xFF3D3868)]),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: enabled ? 0.28 : 0.08), width: 1.2),
        boxShadow: enabled
            ? [BoxShadow(color: gradient.colors.last.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))]
            : null,
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: foreground),
            )
          else if (icon != null)
            Icon(icon, color: enabled ? foreground : Colors.white38, size: fontSize + 6),
          if (busy || icon != null) const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.display(
                fontSize,
                weight: 700,
                color: enabled ? foreground : Colors.white38,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
    return _PressScale(enabled: enabled, onTap: onPressed, child: content);
  }
}

/// Frosted outlined button for secondary actions.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.height = 52,
    this.expand = true,
    this.accent,
    this.fontSize = 15,
    this.radius = 18,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;
  final Color? accent;
  final double fontSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final tint = accent ?? Colors.white;
    final content = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: accent != null ? accent!.withValues(alpha: 0.18) : const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: accent != null ? accent!.withValues(alpha: 0.65) : const Color(0x3DFFFFFF), width: 1.2),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 5, color: enabled ? tint : Colors.white30),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.display(fontSize, weight: 600, color: enabled ? tint : Colors.white30),
            ),
          ),
        ],
      ),
    );
    return _PressScale(enabled: enabled, onTap: onPressed, child: content);
  }
}

/// Round frosted icon button used in headers and HUDs.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.size = 46,
    this.iconSize,
    this.color,
    this.background,
    this.semanticLabel,
    this.badge,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double? iconSize;
  final Color? color;
  final Color? background;
  final String? semanticLabel;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _PressScale(
            enabled: onPressed != null,
            onTap: onPressed,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: background ?? const Color(0x26FFFFFF),
                border: Border.all(color: const Color(0x3DFFFFFF), width: 1.1),
              ),
              child: Icon(icon, size: iconSize ?? size * 0.5, color: onPressed == null ? Colors.white38 : (color ?? Colors.white)),
            ),
          ),
          if (badge != null) Positioned(right: -4, top: -4, child: badge!),
        ],
      ),
    );
    if (semanticLabel == null) return button;
    return Semantics(button: true, label: semanticLabel, child: button);
  }
}
