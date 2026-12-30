import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Row of hearts showing the mistakes left in a level. Lost hearts stay as pale
/// shapes so the row never changes width.
class HeartLives extends StatelessWidget {
  const HeartLives({super.key, required this.lives, this.slots = 3, this.iconSize = 28});

  final int lives;
  final int slots;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final filled = lives.clamp(0, slots);
    return Semantics(
      container: true,
      label: '$filled of $slots hearts left',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < slots; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutBack,
                transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                child: Icon(
                  Icons.favorite_rounded,
                  key: ValueKey(i < filled),
                  size: iconSize,
                  color: i < filled ? AppColors.heart : AppColors.heartEmpty,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
