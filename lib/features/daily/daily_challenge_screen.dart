import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_theme.dart';
import '../../features/rewards/reward_rules.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptics_service.dart';
import '../../state/providers.dart';
import '../../widgets/buttons.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/pills.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/star_row.dart';
import '../../widgets/themed_background.dart';
import '../game/game_board_view.dart';

/// Hub for the daily challenge: today's puzzle, rules, streak and rewards.
class DailyChallengeScreen extends ConsumerWidget {
  const DailyChallengeScreen({super.key});

  void _play(BuildContext context, WidgetRef ref) {
    final services = ref.read(appServicesProvider);
    unawaited(services.audio.playSfx(Sfx.click));
    unawaited(services.haptics.play(HapticType.selection));
    final challenge = ref.read(dailyChallengeProvider);
    Navigator.of(context).push(AppRoutes.dailyPlayRoute(challenge));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenge = ref.watch(dailyChallengeProvider);
    final progress = ref.watch(progressProvider);
    final theme = ref.watch(activeThemeProvider);
    final settings = ref.watch(settingsProvider);
    final premium = ref.watch(premiumActiveProvider);
    final today = progress.dailyFor(challenge.dateKey);
    final completedToday = today?.completed ?? false;
    final attempts = today?.attempts ?? 0;

    final nextStreak = progress.lastDailyCompletedKey == RewardRules.previousDateKey(challenge.date) ||
            progress.lastDailyCompletedKey == challenge.dateKey
        ? progress.dailyStreak
        : 0;
    final projectedStreak = nextStreak > 0 ? nextStreak : 0;
    final baseCoins = completedToday
        ? (today?.coinsEarned ?? challenge.baseCoinReward)
        : challenge.coinsForStars(3);
    final streakBonus = RewardRules.dailyStreakBonus(projectedStreak + 1);

    return ThemedScaffold(
      body: Column(
        children: [
          ScreenHeader(
            title: 'Daily Challenge',
            subtitle: '${challenge.tierLabel} · A new puzzle every day',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GlassCard(
                        radius: 26,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                        borderColor: AppColors.mint.withValues(alpha: 0.4),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        challenge.title,
                                        style: AppText.display(21, weight: 700),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _formatDate(challenge.date),
                                        style: AppText.body(12.5, color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                if (completedToday)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: AppColors.mint.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: AppColors.mint.withValues(alpha: 0.6)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.check_circle_rounded, size: 14, color: AppColors.mint),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Completed',
                                          style: AppText.body(11.5, weight: 800, color: AppColors.mint),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 300),
                                child: AspectRatio(
                                  aspectRatio: challenge.puzzle.cols / challenge.puzzle.rows,
                                  child: StaticBoardPreview(
                                    puzzle: challenge.puzzle,
                                    theme: theme,
                                    glossy: premium && settings.premiumGlossyArrows,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                StatPill(
                                  icon: Icons.grid_view_rounded,
                                  value: '${challenge.arrowCount} arrows',
                                  accent: AppColors.sky,
                                  compact: true,
                                ),
                                StatPill(
                                  icon: Icons.directions_run_rounded,
                                  value: '${challenge.moveLimit} moves',
                                  accent: AppColors.amber,
                                  compact: true,
                                ),
                                StatPill(
                                  icon: Icons.timer_rounded,
                                  value: formatDuration(challenge.timeLimitSeconds),
                                  accent: AppColors.coral,
                                  compact: true,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      GlassCard(
                        radius: 22,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          children: [
                            _InfoRow(
                              icon: Icons.local_fire_department_rounded,
                              color: AppColors.coral,
                              label: 'Current streak',
                              value: progress.dailyStreak == 0
                                  ? 'Start today'
                                  : '${progress.dailyStreak} day${progress.dailyStreak == 1 ? '' : 's'}',
                            ),
                            _divider(),
                            _InfoRow(
                              icon: Icons.emoji_events_rounded,
                              color: AppColors.gold,
                              label: 'Best streak',
                              value: '${progress.bestDailyStreak} day${progress.bestDailyStreak == 1 ? '' : 's'}',
                            ),
                            _divider(),
                            _InfoRow(
                              icon: Icons.monetization_on_rounded,
                              color: AppColors.gold,
                              label: completedToday ? 'Coins earned today' : 'Max reward today',
                              value: '$baseCoins coins + $streakBonus streak',
                            ),
                            _divider(),
                            _InfoRow(
                              icon: Icons.replay_rounded,
                              color: AppColors.sky,
                              label: 'Attempts today',
                              value: '$attempts',
                            ),
                            if (completedToday && today != null) ...[
                              _divider(),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Best result today',
                                      style: AppText.body(13.5, weight: 700, color: AppColors.textSecondary),
                                    ),
                                  ),
                                  StarRow(stars: today.stars, size: 16, spacing: 1),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      GlassCard(
                        radius: 22,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('How it works', style: AppText.display(15.5, weight: 700)),
                            const SizedBox(height: 8),
                            _Rule(
                              icon: Icons.touch_app_rounded,
                              text: 'Clear every arrow within ${challenge.moveLimit} moves and ${formatDuration(challenge.timeLimitSeconds)}.',
                            ),
                            _Rule(
                              icon: Icons.star_rounded,
                              text: 'Stars: 3★ for a clean run (no hints, at most 2 wrong taps), 2★ with up to 1 hint, 1★ otherwise.',
                            ),
                            _Rule(
                              icon: Icons.replay_rounded,
                              text: 'Retries are free, but only the first completion each day pays coins.',
                            ),
                            _Rule(
                              icon: Icons.card_giftcard_rounded,
                              text: 'Come back every day to grow your streak — a longer streak pays a bigger bonus (up to +70 coins).',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      GradientButton(
                        label: completedToday ? 'Play Again' : 'Start Challenge',
                        icon: Icons.play_arrow_rounded,
                        height: 60,
                        fontSize: 19,
                        gradient: AppColors.mintGradient,
                        foreground: const Color(0xFF00382A),
                        onPressed: () => _play(context, ref),
                      ),
                      if (completedToday) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Replays do not grant extra coins, but you can still improve your stars and time.',
                          textAlign: TextAlign.center,
                          style: AppText.body(12, color: AppColors.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
      );

  static String _formatDate(DateTime date) {
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${weekdays[date.weekday - 1]} · ${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.color, required this.label, required this.value});

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(13.5, weight: 700, color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 0,
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.display(14, weight: 700),
          ),
        ),
      ],
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 16, color: AppColors.amber),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: AppText.body(13, color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}
