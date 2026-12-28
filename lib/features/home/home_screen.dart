import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_theme.dart';
import '../../game_engine/level_catalog.dart';
import '../../models/achievement.dart';
import '../../models/player_progress.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptics_service.dart';
import '../../state/progress_controller.dart';
import '../../state/providers.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/buttons.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/pills.dart';
import '../../widgets/themed_background.dart';
import '../levels/progression.dart';
import '../rewards/reward_rules.dart';

/// Main menu: continue playing, jump to any mode and see the wallet at a glance.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _loginChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowLoginReward());
  }

  Future<void> _maybeShowLoginReward({bool force = false}) async {
    if (!mounted) return;
    if (_loginChecked && !force) return;
    _loginChecked = true;
    final now = ref.read(appServicesProvider).clock();
    if (!RewardRules.canClaimLoginReward(ref.read(progressProvider), now)) {
      if (force) _snack('Come back tomorrow for your next reward!');
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const LoginRewardDialog(),
    );
  }

  void _click() {
    final services = ref.read(appServicesProvider);
    unawaited(services.audio.playSfx(Sfx.click));
    unawaited(services.haptics.play(HapticType.selection));
  }

  void _go(String route) {
    _click();
    unawaited(Navigator.of(context).pushNamed(route));
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _play(LevelCatalog catalog) {
    if (catalog.length == 0) {
      _snack('No levels are available right now.');
      return;
    }
    final premium = ref.read(premiumActiveProvider);
    final progress = ref.read(progressProvider);
    final level = Progression.nextLevelToPlay(catalog, progress, isPremium: premium);
    if (level == null) return;
    _click();
    ref.read(progressProvider.notifier).recordLevelStarted(level.id);
    unawaited(Navigator.of(context).pushNamed(AppRoutes.game, arguments: level));
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final progress = ref.watch(progressProvider);
    final premium = ref.watch(premiumActiveProvider);
    final daily = ref.watch(dailyChallengeProvider);
    final clock = ref.watch(appServicesProvider).clock;
    final now = clock();
    final canClaimGift = RewardRules.canClaimLoginReward(progress, now);

    LevelDefinitionSummary? nextInfo;
    if (catalog.length > 0) {
      final next = Progression.nextLevelToPlay(catalog, progress, isPremium: premium);
      if (next != null) {
        nextInfo = LevelDefinitionSummary(id: next.id, rows: next.rows, cols: next.cols, difficulty: next.difficulty);
      }
    }
    final freeCount = catalog.freeLevelCount;
    final completed = progress.levelsCompleted;
    final dailyDone = progress.isDailyCompleted(daily.dateKey);

    return ThemedScaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (constraints.maxHeight - 26).clamp(0.0, double.infinity)),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildTopBar(canClaimGift),
                      const SizedBox(height: 10),
                      const BrandLogo(size: 96, glow: true),
                      const SizedBox(height: 14),
                      ShaderMask(
                        shaderCallback: (rect) => AppColors.primaryGradient.createShader(rect),
                        blendMode: BlendMode.srcIn,
                        child: Text(
                          'ARROW ESCAPE',
                          textAlign: TextAlign.center,
                          style: AppText.display(34, weight: 700, color: Colors.white, letterSpacing: 1.6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Clear the path. Set them free.',
                        textAlign: TextAlign.center,
                        style: AppText.body(14, weight: 700, color: AppColors.textSecondary),
                      ),
                      if (premium) ...const [
                        SizedBox(height: 10),
                        PremiumBadge(),
                      ],
                      const SizedBox(height: 24),
                      GradientButton(
                        label: nextInfo == null
                            ? 'Play'
                            : (completed == 0 ? 'Play Level ${nextInfo.id}' : 'Continue · Level ${nextInfo.id}'),
                        icon: Icons.play_arrow_rounded,
                        height: 64,
                        fontSize: 20,
                        radius: 22,
                        onPressed: catalog.length == 0 ? null : () => _play(catalog),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _MenuButton(
                              label: 'Levels',
                              icon: Icons.grid_view_rounded,
                              onTap: () => _go(AppRoutes.levels),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _MenuButton(
                              label: 'Daily',
                              icon: Icons.event_available_rounded,
                              accent: AppColors.mint,
                              badgeDot: !dailyDone,
                              onTap: () => _go(AppRoutes.daily),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _MenuButton(
                              label: 'Shop',
                              icon: Icons.storefront_rounded,
                              accent: AppColors.gold,
                              onTap: () => _go(AppRoutes.shop),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _MenuButton(
                              label: 'Stats',
                              icon: Icons.insights_rounded,
                              accent: AppColors.sky,
                              badgeCount: _claimableAchievements(progress, premium),
                              onTap: () => _go(AppRoutes.statistics),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _ProgressStrip(
                        progress: progress,
                        freeCount: freeCount,
                        maxStars: freeCount * 3,
                      ),
                      if (!premium) ...[
                        const SizedBox(height: 12),
                        _PremiumTeaser(onTap: () => _go(AppRoutes.shop)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  int _claimableAchievements(PlayerProgress progress, bool premium) =>
      Achievements.claimableCount(progress, isPremium: premium);

  Widget _buildTopBar(bool canClaimGift) {
    return Row(
      children: [
        CoinPill(onTap: () => _go(AppRoutes.shop)),
        const SizedBox(width: 8),
        HintPill(onTap: () => _go(AppRoutes.shop)),
        const Spacer(),
        if (canClaimGift) ...[
          CircleIconButton(
            icon: Icons.card_giftcard_rounded,
            color: const Color(0xFF2B1600),
            background: AppColors.gold,
            semanticLabel: 'Daily reward ready to claim',
            badge: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.danger,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.bgDeep, width: 2),
              ),
            ),
            onPressed: () => unawaited(_maybeShowLoginReward(force: true)),
          ),
          const SizedBox(width: 8),
        ],
        CircleIconButton(
          icon: Icons.settings_rounded,
          semanticLabel: 'Settings',
          onPressed: () => _go(AppRoutes.settings),
        ),
      ],
    );
  }
}

/// Lightweight summary so the home screen does not need the full level model.
class LevelDefinitionSummary {
  const LevelDefinitionSummary({required this.id, required this.rows, required this.cols, required this.difficulty});
  final int id;
  final int rows;
  final int cols;
  final int difficulty;
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.accent,
    this.badgeDot = false,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? accent;
  final bool badgeDot;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GlassButton(
          label: label,
          icon: icon,
          accent: accent,
          height: 58,
          fontSize: 16,
          radius: 20,
          onPressed: onTap,
        ),
        if (badgeDot)
          Positioned(
            right: 10,
            top: 8,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: AppColors.coral,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.bgDeep, width: 2),
              ),
            ),
          ),
        if (badgeCount > 0)
          Positioned(
            right: 8,
            top: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.bgDeep, width: 1.5),
              ),
              child: Text(
                '$badgeCount',
                style: AppText.display(11, weight: 700, color: const Color(0xFF2B1600)),
              ),
            ),
          ),
      ],
    );
  }
}

class _ProgressStrip extends StatelessWidget {
  const _ProgressStrip({required this.progress, required this.freeCount, required this.maxStars});

  final PlayerProgress progress;
  final int freeCount;
  final int maxStars;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      radius: 22,
      child: Row(
        children: [
          Expanded(
            child: _StatCell(
              icon: Icons.flag_rounded,
              color: AppColors.mint,
              value: '${progress.levelsCompleted}',
              label: freeCount > 0 ? 'of $freeCount levels' : 'levels cleared',
            ),
          ),
          _divider(),
          Expanded(
            child: _StatCell(
              icon: Icons.star_rounded,
              color: AppColors.gold,
              value: '${progress.totalStars}',
              label: maxStars > 0 ? 'of $maxStars stars' : 'stars earned',
            ),
          ),
          _divider(),
          Expanded(
            child: _StatCell(
              icon: Icons.local_fire_department_rounded,
              color: AppColors.coral,
              value: '${progress.dailyStreak}',
              label: progress.dailyStreak == 1 ? 'day streak' : 'day streak',
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 34, color: Colors.white.withValues(alpha: 0.12));
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.icon, required this.color, required this.value, required this.label});

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 4),
            Text(value, style: AppText.display(19, weight: 700)),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.body(11, weight: 700, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _PremiumTeaser extends StatelessWidget {
  const _PremiumTeaser({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: AppColors.amber.withValues(alpha: 0.55),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x33FFB23F), Color(0x1AFF6B57)],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(gradient: AppColors.premiumGradient, shape: BoxShape.circle),
            child: const Icon(Icons.workspace_premium_rounded, size: 22, color: Color(0xFF3A1D00)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Go Premium', style: AppText.display(15.5, weight: 700, color: const Color(0xFFFFE7B0))),
                Text(
                  'No ads · Unlimited hints · Exclusive themes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFFFE7B0)),
        ],
      ),
    );
  }
}

/// Seven-day login reward dialog. Shows the cycle, highlights the pending day
/// and claims the reward through [ProgressController.claimDailyLogin].
class LoginRewardDialog extends ConsumerStatefulWidget {
  const LoginRewardDialog({super.key});

  @override
  ConsumerState<LoginRewardDialog> createState() => _LoginRewardDialogState();
}

class _LoginRewardDialogState extends ConsumerState<LoginRewardDialog> {
  LoginClaim? _claim;

  void _claimReward() {
    final claim = ref.read(progressProvider.notifier).claimDailyLogin();
    if (claim == null) {
      Navigator.of(context).pop();
      return;
    }
    final services = ref.read(appServicesProvider);
    unawaited(services.audio.playSfx(Sfx.coin));
    unawaited(services.haptics.play(HapticType.medium));
    setState(() => _claim = claim);
  }

  @override
  Widget build(BuildContext context) {
    final claim = _claim;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
          color: const Color(0xF2261C6E),
          borderColor: AppColors.gold.withValues(alpha: 0.55),
          child: claim != null ? _buildClaimed(claim) : _buildPending(),
        ),
      ),
    );
  }

  Widget _buildPending() {
    final progress = ref.watch(progressProvider);
    final now = ref.read(appServicesProvider).clock();
    final pendingDay = RewardRules.pendingLoginCycleDay(progress, now);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            color: AppColors.gold.withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.card_giftcard_rounded, size: 34, color: AppColors.gold),
        ),
        const SizedBox(height: 10),
        Text('Daily Reward', style: AppText.display(25, weight: 700), textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(
          pendingDay == 7 ? 'Day 7 — the big reward is ready!' : 'Day $pendingDay of 7 · Login each day for bigger rewards',
          textAlign: TextAlign.center,
          style: AppText.body(13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 320 ? 4 : 3;
            const spacing = 8.0;
            final tileWidth = (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              alignment: WrapAlignment.center,
              children: [
                for (final reward in RewardRules.loginCycle)
                  _RewardTile(
                    reward: reward,
                    width: tileWidth,
                    state: reward.day < pendingDay
                        ? _RewardTileState.claimed
                        : (reward.day == pendingDay ? _RewardTileState.today : _RewardTileState.upcoming),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        GradientButton(
          label: 'Claim Reward',
          icon: Icons.redeem_rounded,
          onPressed: _claimReward,
        ),
      ],
    );
  }

  Widget _buildClaimed(LoginClaim claim) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 380),
          curve: Curves.elasticOut,
          builder: (context, value, child) => Transform.scale(scale: value, child: child),
          child: Container(
            width: 78,
            height: 78,
            decoration: const BoxDecoration(
              gradient: AppColors.premiumGradient,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Color(0x66FFB23F), blurRadius: 22)],
            ),
            child: const Icon(Icons.card_giftcard_rounded, size: 40, color: Color(0xFF3A1D00)),
          ),
        ),
        const SizedBox(height: 14),
        Text('Reward Claimed!', style: AppText.display(26, weight: 700), textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text('Day ${claim.cycleDay} reward', style: AppText.body(13.5, color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            if (claim.reward.coins > 0)
              _RewardChip(icon: Icons.monetization_on_rounded, color: AppColors.gold, label: '+${claim.reward.coins} coins'),
            if (claim.reward.hints > 0)
              _RewardChip(
                icon: Icons.lightbulb_rounded,
                color: AppColors.amber,
                label: '+${claim.reward.hints} hint${claim.reward.hints == 1 ? '' : 's'}',
              ),
          ],
        ),
        if (claim.cycleDay == 7) ...[
          const SizedBox(height: 10),
          Text(
            'Come back tomorrow to start the cycle again.',
            textAlign: TextAlign.center,
            style: AppText.body(12.5, color: AppColors.textMuted),
          ),
        ],
        const SizedBox(height: 20),
        GradientButton(
          label: "Let's Play",
          icon: Icons.play_arrow_rounded,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

enum _RewardTileState { claimed, today, upcoming }

class _RewardTile extends StatelessWidget {
  const _RewardTile({required this.reward, required this.width, required this.state});

  final LoginReward reward;
  final double width;
  final _RewardTileState state;

  @override
  Widget build(BuildContext context) {
    final isToday = state == _RewardTileState.today;
    final claimed = state == _RewardTileState.claimed;
    final Color fg;
    if (isToday) {
      fg = const Color(0xFF2B1600);
    } else if (claimed) {
      fg = AppColors.textMuted;
    } else {
      fg = AppColors.textPrimary;
    }
    final icon = reward.coins > 0 ? Icons.monetization_on_rounded : Icons.lightbulb_rounded;
    final value = reward.coins > 0 ? '${reward.coins}' : '${reward.hints}';
    final unit = reward.coins > 0 ? 'coins' : (reward.hints == 1 ? 'hint' : 'hints');
    return Container(
      width: width,
      height: 78,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
      decoration: BoxDecoration(
        gradient: isToday ? AppColors.premiumGradient : null,
        color: isToday ? null : (claimed ? const Color(0x0FFFFFFF) : const Color(0x1FFFFFFF)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isToday ? const Color(0xFFFFE08A) : const Color(0x2EFFFFFF),
          width: isToday ? 1.8 : 1.1,
        ),
        boxShadow: isToday ? const [BoxShadow(color: Color(0x55FFB23F), blurRadius: 14, offset: Offset(0, 4))] : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Day ${reward.day}',
                style: AppText.body(10, weight: 800, color: isToday ? const Color(0xCC2B1600) : AppColors.textMuted),
              ),
              if (claimed) ...[
                const SizedBox(width: 3),
                Icon(Icons.check_circle_rounded, size: 11, color: AppColors.mint.withValues(alpha: 0.8)),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Icon(icon, size: 19, color: isToday ? fg : (claimed ? AppColors.textMuted : AppColors.gold)),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              isToday ? '$value $unit' : value,
              style: AppText.display(13, weight: 700, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardChip extends StatelessWidget {
  const _RewardChip({required this.icon, required this.color, required this.label});
  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 6),
          Text(label, style: AppText.display(15, weight: 700, color: Colors.white)),
        ],
      ),
    );
  }
}
