import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../features/rewards/reward_rules.dart';
import '../state/providers.dart';

/// Small rounded label with an icon, value and optional "+" action.
class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.icon,
    required this.value,
    required this.accent,
    this.onTap,
    this.trailingIcon,
    this.semanticLabel,
    this.compact = false,
  });

  final IconData icon;
  final String value;
  final Color accent;
  final VoidCallback? onTap;
  final IconData? trailingIcon;
  final String? semanticLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      height: compact ? 34 : 38,
      padding: EdgeInsets.only(left: compact ? 5 : 6, right: trailingIcon != null ? 6 : 14),
      decoration: BoxDecoration(
        color: const Color(0x22FFFFFF),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x30FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 24 : 28,
            height: compact ? 24 : 28,
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.22), shape: BoxShape.circle),
            child: Icon(icon, size: compact ? 15 : 17, color: accent),
          ),
          SizedBox(width: compact ? 6 : 8),
          Text(
            value,
            style: AppText.display(compact ? 13 : 14, weight: 700, color: Colors.white),
          ),
          if (trailingIcon != null) ...[
            const SizedBox(width: 6),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              child: Icon(trailingIcon, size: 15, color: const Color(0xFF2B1600)),
            ),
          ],
        ],
      ),
    );
    final tappable = onTap == null
        ? pill
        : GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: pill);
    return Semantics(button: onTap != null, label: semanticLabel, child: tappable);
  }
}

/// Coin wallet pill bound to the save file.
class CoinPill extends ConsumerWidget {
  const CoinPill({super.key, this.onTap, this.compact = false, this.showPlus = true});

  final VoidCallback? onTap;
  final bool compact;
  final bool showPlus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coins = ref.watch(progressProvider.select((p) => p.coins));
    return StatPill(
      icon: Icons.monetization_on_rounded,
      value: '$coins',
      accent: AppColors.gold,
      onTap: onTap,
      trailingIcon: showPlus ? Icons.add_rounded : null,
      semanticLabel: '$coins coins',
      compact: compact,
    );
  }
}

/// Hint wallet pill bound to the save file. Shows ∞ for premium members.
class HintPill extends ConsumerWidget {
  const HintPill({super.key, this.onTap, this.compact = false, this.showPlus = true});

  final VoidCallback? onTap;
  final bool compact;
  final bool showPlus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final premium = ref.watch(premiumActiveProvider);
    final hints = ref.watch(progressProvider.select((p) => p.hints));
    return StatPill(
      icon: Icons.lightbulb_rounded,
      value: premium ? '∞' : '$hints',
      accent: AppColors.amber,
      onTap: premium ? null : onTap,
      trailingIcon: showPlus && !premium ? Icons.add_rounded : null,
      semanticLabel: premium ? 'Unlimited hints' : '$hints hints',
      compact: compact,
    );
  }
}

/// Premium crown badge.
class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: compact ? 3 : 5),
      decoration: BoxDecoration(
        gradient: AppColors.premiumGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium_rounded, size: compact ? 13 : 15, color: const Color(0xFF3A1D00)),
          const SizedBox(width: 4),
          Text(
            'PREMIUM',
            style: AppText.display(compact ? 10 : 11, weight: 700, color: const Color(0xFF3A1D00), letterSpacing: 0.6),
          ),
        ],
      ),
    );
  }
}

/// Formats seconds as m:ss (or h:mm:ss for long sessions).
String formatDuration(int totalSeconds) {
  final s = totalSeconds.clamp(0, 1 << 30);
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  if (h > 0) return '${h}h ${m}m';
  if (m > 0) return '${m}m ${sec.toString().padLeft(2, '0')}s';
  return '${sec}s';
}

/// "3 free hints per day" caption for hint-related UI.
String get freeHintsCaption => '${RewardRules.freeHintsPerDay} free hints refill every day';
