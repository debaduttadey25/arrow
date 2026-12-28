import 'package:material_ui/material_ui.dart';

/// Three-star rating display.
class StarRow extends StatelessWidget {
  const StarRow({
    super.key,
    required this.stars,
    this.size = 18,
    this.spacing = 1,
    this.filledColor = const Color(0xFFFFD166),
    this.emptyColor = const Color(0x40FFFFFF),
    this.showEmpty = true,
  });

  final int stars;
  final double size;
  final double spacing;
  final Color filledColor;
  final Color emptyColor;
  final bool showEmpty;

  @override
  Widget build(BuildContext context) {
    final count = stars.clamp(0, 3);
    return Semantics(
      label: '$count of 3 stars',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            if (i < count || showEmpty)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: spacing),
                child: Icon(
                  i < count ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: size,
                  color: i < count ? filledColor : emptyColor,
                ),
              ),
        ],
      ),
    );
  }
}
