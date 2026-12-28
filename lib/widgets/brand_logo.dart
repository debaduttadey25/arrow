import 'package:material_ui/material_ui.dart';

/// Rounded brand mark (the app icon artwork) drawn from bundled assets.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 72, this.radiusFactor = 0.24, this.glow = false});

  final double size;
  final double radiusFactor;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final radius = size * radiusFactor;
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        'assets/branding/logo_mark.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Arrow Escape logo',
      ),
    );
    if (!glow) return image;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [BoxShadow(color: Color(0x66FF8A3D), blurRadius: 28, offset: Offset(0, 8))],
      ),
      child: image,
    );
  }
}
