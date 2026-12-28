import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../game_engine/level_catalog.dart';
import '../../models/achievement.dart';
import '../../models/player_progress.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptics_service.dart';
import '../../state/providers.dart';
import '../../widgets/buttons.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/pills.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/themed_background.dart';
import '../levels/progression.dart';

/// Player statistics and achievements.
class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  int _tab = 0;

  void _click() {
    final services = ref.read(appServicesProvider);
    unawaited(services.audio.playSfx(Sfx.click));
    unawaited(services.haptics.play(HapticType.selection));
  }

  void _claim(AchievementStatus status) {
    final premium = ref.read(premiumActiveProvider);
    final coins = ref.read(progressProvider.notifier).claimAchievement(status.definition.id, isPremium: premium);
    if (coins <= 0) return;
    final services = ref.read(appServicesProvider);
    unawaited(services.audio.playSfx(Sfx.coin));
    unawaited(services.haptics.play(HapticType.light));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('+$coins coins — ${status.definition.title} claimed!')));
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final catalog = ref.watch(catalogProvider);
    final premium = ref.watch(premiumActiveProvider);
    final achievements = Achievements.evaluate(progress, isPremium: premium);
    final claimable = achievements.where((a) => a.claimable).length;

    return ThemedScaffold(
      body: Column(
        children: [
          const ScreenHeader(title: 'Statistics', subtitle: 'Your escape record'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _TabBar(
                  index: _tab,
                  labels: ['Stats', claimable > 0 ? 'Achievements ($claimable)' : 'Achievements'],
                  onChanged: (i) {
                    _click();
                    setState(() => _tab = i);
                  },
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: _tab == 0
                      ? _StatsTab(progress: progress, catalog: catalog)
                      : _AchievementsTab(achievements: achievements, onClaim: _claim),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.index, required this.labels, required this.onChanged});

  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x2EFFFFFF)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: i == index ? AppColors.primaryGradient : null,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: i == index
                        ? const [BoxShadow(color: Color(0x44FF8A3D), blurRadius: 10, offset: Offset(0, 3))]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.display(
                      14.5,
                      weight: 700,
                      color: i == index ? const Color(0xFF2B1600) : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatsTab extends StatelessWidget {
  const _StatsTab({required this.progress, required this.catalog});

  final PlayerProgress progress;
  final LevelCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final freeLevels = catalog.freeLevelCount;
    final tiles = <_StatTileData>[
      _StatTileData(Icons.flag_rounded, AppColors.mint, '${progress.levelsCompleted}',
          freeLevels > 0 ? 'of $freeLevels levels' : 'levels cleared'),
      _StatTileData(Icons.star_rounded, AppColors.gold, '${progress.totalStars}', 'stars earned'),
      _StatTileData(Icons.auto_awesome_rounded, AppColors.amber, '${progress.perfectLevels}', 'perfect levels'),
      _StatTileData(Icons.local_fire_department_rounded, AppColors.coral, '${progress.dailyStreak}', 'daily streak'),
      _StatTileData(Icons.event_available_rounded, AppColors.sky, '${progress.dailyChallengesCompleted}', 'dailies cleared'),
      _StatTileData(Icons.emoji_events_rounded, AppColors.gold, '${progress.bestDailyStreak}', 'best streak'),
      _StatTileData(Icons.monetization_on_rounded, AppColors.gold, '${progress.coinsEarnedTotal}', 'coins earned'),
      _StatTileData(Icons.shopping_bag_rounded, AppColors.pink, '${progress.coinsSpentTotal}', 'coins spent'),
      _StatTileData(Icons.lightbulb_rounded, AppColors.amber, '${progress.hintsUsedTotal}', 'hints used'),
      _StatTileData(Icons.undo_rounded, AppColors.violet, '${progress.undosUsed}', 'undos'),
      _StatTileData(Icons.touch_app_rounded, AppColors.sky, '${progress.totalTaps}', 'total taps'),
      _StatTileData(Icons.timer_rounded, AppColors.mint, formatDuration(progress.totalPlaySeconds), 'time played'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 420 ? 3 : 2;
            const spacing = 10.0;
            final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final tile in tiles)
                  SizedBox(
                    width: width,
                    child: GlassCard(
                      radius: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      shadow: false,
                      child: Column(
                        children: [
                          Icon(tile.icon, color: tile.color, size: 22),
                          const SizedBox(height: 5),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(tile.value, style: AppText.display(19, weight: 700)),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            tile.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(11.5, weight: 700, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            'CAMPAIGN PROGRESS',
            style: AppText.body(11.5, weight: 800, color: AppColors.textMuted).copyWith(letterSpacing: 1.2),
          ),
        ),
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            children: [
              for (final chapter in LevelCatalog.chapters) _ChapterProgressRow(catalog: catalog, chapter: chapter, progress: progress),
            ],
          ),
        ),
        if (progress.fastestDailySeconds > 0) ...[
          const SizedBox(height: 12),
          GlassCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shadow: false,
            child: Row(
              children: [
                const Icon(Icons.bolt_rounded, color: AppColors.amber, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Fastest daily challenge', style: AppText.body(13.5, weight: 700, color: AppColors.textSecondary)),
                ),
                Text(formatDuration(progress.fastestDailySeconds), style: AppText.display(15, weight: 700)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StatTileData {
  const _StatTileData(this.icon, this.color, this.value, this.label);
  final IconData icon;
  final Color color;
  final String value;
  final String label;
}

class _ChapterProgressRow extends StatelessWidget {
  const _ChapterProgressRow({required this.catalog, required this.chapter, required this.progress});

  final LevelCatalog catalog;
  final LevelChapter chapter;
  final PlayerProgress progress;

  @override
  Widget build(BuildContext context) {
    final levels = catalog.inChapter(chapter);
    var completed = 0;
    for (final level in levels) {
      if (progress.recordFor(level.id).isCompleted) completed++;
    }
    final total = levels.isEmpty ? chapter.levelCount : levels.length;
    final stars = Progression.chapterStars(catalog, chapter, progress);
    final maxStars = Progression.chapterMaxStars(chapter);
    final ratio = total == 0 ? 0.0 : completed / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (chapter.isPremium)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.workspace_premium_rounded, size: 15, color: AppColors.gold),
                ),
              Expanded(
                child: Text(
                  chapter.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(14, weight: 600),
                ),
              ),
              const Icon(Icons.star_rounded, size: 14, color: AppColors.gold),
              const SizedBox(width: 2),
              Text(
                '$stars/$maxStars',
                style: AppText.body(12, weight: 800, color: AppColors.textSecondary),
              ),
              const SizedBox(width: 8),
              Text(
                '$completed/$total',
                style: AppText.body(12, weight: 800, color: AppColors.mint),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: AlwaysStoppedAnimation<Color>(chapter.isPremium ? AppColors.gold : AppColors.mint),
            ),
          ),
        ],
      ),
    );
  }
}

class _AchievementsTab extends StatelessWidget {
  const _AchievementsTab({required this.achievements, required this.onClaim});

  final List<AchievementStatus> achievements;
  final ValueChanged<AchievementStatus> onClaim;

  static IconData _iconFor(String key) {
    switch (key) {
      case 'flag':
        return Icons.flag_rounded;
      case 'star':
        return Icons.star_rounded;
      case 'medal':
        return Icons.military_tech_rounded;
      case 'diamond':
        return Icons.diamond_rounded;
      case 'sparkle':
        return Icons.auto_awesome_rounded;
      case 'stars':
        return Icons.grade_rounded;
      case 'fire':
        return Icons.local_fire_department_rounded;
      case 'bolt':
        return Icons.bolt_rounded;
      case 'timer':
        return Icons.timer_rounded;
      case 'bulb':
        return Icons.lightbulb_rounded;
      case 'undo':
        return Icons.undo_rounded;
      case 'savings':
        return Icons.savings_rounded;
      case 'crown':
        return Icons.workspace_premium_rounded;
      default:
        return Icons.emoji_events_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = achievements.where((a) => a.unlocked).length;
    final claimed = achievements.where((a) => a.claimed).length;
    // Claimable first (keeping original order within each group), then in-progress, then claimed.
    final sorted = [...achievements.where((a) => a.claimable), ...achievements.where((a) => !a.unlocked), ...achievements.where((a) => a.unlocked && !a.claimable)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shadow: false,
          child: Row(
            children: [
              const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$unlocked of ${achievements.length} unlocked · $claimed claimed',
                  style: AppText.body(13.5, weight: 700, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final status in sorted)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AchievementCard(status: status, icon: _iconFor(status.definition.iconKey), onClaim: () => onClaim(status)),
          ),
      ],
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({required this.status, required this.icon, required this.onClaim});

  final AchievementStatus status;
  final IconData icon;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final def = status.definition;
    final claimable = status.claimable;
    final claimed = status.claimed;
    final unlocked = status.unlocked;
    final percent = (status.ratio * 100).floor();

    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      borderColor: claimable ? AppColors.gold.withValues(alpha: 0.7) : null,
      gradient: claimable
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0x30FFB23F), Color(0x10FF6B57)],
            )
          : null,
      shadow: false,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: unlocked ? AppColors.premiumGradient : null,
              color: unlocked ? null : const Color(0x1FFFFFFF),
              shape: BoxShape.circle,
              border: unlocked ? null : Border.all(color: Colors.white24),
            ),
            child: Icon(icon, size: 24, color: unlocked ? const Color(0xFF3A1D00) : AppColors.textMuted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        def.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.display(15, weight: 700),
                      ),
                    ),
                    const Icon(Icons.monetization_on_rounded, size: 14, color: AppColors.gold),
                    const SizedBox(width: 3),
                    Text(
                      '${def.rewardCoins}',
                      style: AppText.body(12.5, weight: 800, color: AppColors.gold),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  def.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: status.ratio,
                          minHeight: 5,
                          backgroundColor: Colors.white.withValues(alpha: 0.10),
                          valueColor: AlwaysStoppedAnimation<Color>(unlocked ? AppColors.gold : AppColors.violet),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${status.progress}/${def.target}',
                      style: AppText.body(11.5, weight: 800, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (claimed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.mint.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.mint.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_rounded, size: 14, color: AppColors.mint),
                  const SizedBox(width: 3),
                  Text('Claimed', style: AppText.body(11.5, weight: 800, color: AppColors.mint)),
                ],
              ),
            )
          else if (unlocked)
            SizedBox(
              width: 82,
              child: GradientButton(
                label: 'Claim',
                onPressed: onClaim,
                height: 40,
                fontSize: 13.5,
                radius: 13,
                gradient: AppColors.premiumGradient,
                foreground: const Color(0xFF3A1D00),
              ),
            )
          else
            SizedBox(
              width: 48,
              child: Text(
                '$percent%',
                textAlign: TextAlign.center,
                style: AppText.body(12.5, weight: 800, color: AppColors.textMuted),
              ),
            ),
        ],
      ),
    );
  }
}
