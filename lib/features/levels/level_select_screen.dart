import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_theme.dart';
import '../../game_engine/level_catalog.dart';
import '../../game_engine/level_definition.dart';
import '../../models/level_record.dart';
import '../../models/player_progress.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptics_service.dart';
import '../../state/providers.dart';
import '../../widgets/buttons.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/star_row.dart';
import '../../widgets/themed_background.dart';
import 'progression.dart';

/// Campaign map grouped into chapters, with a tile per level showing stars and
/// lock state.
class LevelSelectScreen extends ConsumerStatefulWidget {
  const LevelSelectScreen({super.key});

  @override
  ConsumerState<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends ConsumerState<LevelSelectScreen> {
  int? _selectedChapter;

  void _click() {
    final services = ref.read(appServicesProvider);
    unawaited(services.audio.playSfx(Sfx.click));
    unawaited(services.haptics.play(HapticType.selection));
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  int _defaultChapter(LevelCatalog catalog, PlayerProgress progress, bool premium) {
    final next = Progression.nextLevelToPlay(catalog, progress, isPremium: premium);
    if (next != null) {
      for (final chapter in LevelCatalog.chapters) {
        if (next.id >= chapter.fromId && next.id <= chapter.toId) return chapter.index;
      }
    }
    return 0;
  }

  void _openLevel(LevelDefinition level, LevelLockReason reason) {
    if (reason == LevelLockReason.none) {
      _click();
      ref.read(progressProvider.notifier).recordLevelStarted(level.id);
      unawaited(Navigator.of(context).pushNamed(AppRoutes.game, arguments: level));
      return;
    }
    if (reason == LevelLockReason.premium) {
      _click();
      unawaited(_showPremiumDialog());
      return;
    }
    unawaited(ref.read(appServicesProvider).audio.playSfx(Sfx.error));
    _snack('Complete Level ${level.id - 1} to unlock this level.');
  }

  Future<void> _showPremiumDialog() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.workspace_premium_rounded, color: AppColors.gold, size: 40),
        title: const Text('Premium Vault'),
        content: const Text(
          'Levels 101–120 are exclusive expert boards for Premium members, alongside no ads, unlimited hints and four premium themes.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('See Premium')),
        ],
      ),
    );
    if (go == true && mounted) {
      unawaited(Navigator.of(context).pushNamed(AppRoutes.shop));
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final progress = ref.watch(progressProvider);
    final premium = ref.watch(premiumActiveProvider);
    final chapters = LevelCatalog.chapters;
    final selectedIndex = _selectedChapter ?? _defaultChapter(catalog, progress, premium);
    final chapter = chapters[selectedIndex.clamp(0, chapters.length - 1)];
    final totalStars = catalog.length == 0 ? 0 : Progression.totalCatalogStars(catalog, progress);
    final maxStars = (catalog.length * 3);

    return ThemedScaffold(
      showBanner: true,
      body: Column(
        children: [
          ScreenHeader(
            title: 'Levels',
            subtitle: catalog.length == 0 ? 'No levels loaded' : '$totalStars of $maxStars stars collected',
          ),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: chapters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final c = chapters[i];
                final selected = i == selectedIndex;
                final locked = c.isPremium && !premium;
                return _ChapterChip(
                  chapter: c,
                  selected: selected,
                  locked: locked,
                  onTap: () {
                    _click();
                    setState(() => _selectedChapter = i);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: catalog.length == 0
                ? const _EmptyCatalog()
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 22),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _ChapterHeader(
                              catalog: catalog,
                              chapter: chapter,
                              progress: progress,
                              premium: premium,
                            ),
                            const SizedBox(height: 12),
                            if (chapter.isPremium && !premium)
                              _PremiumChapterBody(onUnlock: () => unawaited(_showPremiumDialog()))
                            else
                              _LevelGrid(
                                levels: catalog.inChapter(chapter),
                                progress: progress,
                                premium: premium,
                                onTap: _openLevel,
                              ),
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
}

class _ChapterChip extends StatelessWidget {
  const _ChapterChip({required this.chapter, required this.selected, required this.locked, required this.onTap});

  final LevelChapter chapter;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected ? AppColors.primaryGradient : null,
          color: selected ? null : const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? const Color(0x80FFFFFF) : const Color(0x33FFFFFF),
            width: selected ? 1.4 : 1.1,
          ),
          boxShadow: selected
              ? const [BoxShadow(color: Color(0x55FF8A3D), blurRadius: 12, offset: Offset(0, 4))]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (locked)
              Padding(
                padding: const EdgeInsets.only(right: 5),
                child: Icon(Icons.lock_rounded, size: 14, color: selected ? const Color(0xFF2B1600) : AppColors.gold),
              ),
            Text(
              '${chapter.index + 1}. ${chapter.title}',
              style: AppText.display(
                14,
                weight: 600,
                color: selected ? const Color(0xFF2B1600) : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChapterHeader extends StatelessWidget {
  const _ChapterHeader({
    required this.catalog,
    required this.chapter,
    required this.progress,
    required this.premium,
  });

  final LevelCatalog catalog;
  final LevelChapter chapter;
  final PlayerProgress progress;
  final bool premium;

  @override
  Widget build(BuildContext context) {
    final earned = Progression.chapterStars(catalog, chapter, progress);
    final maxStars = Progression.chapterMaxStars(chapter);
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      borderColor: chapter.isPremium ? AppColors.gold.withValues(alpha: 0.5) : null,
      gradient: chapter.isPremium
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0x33FFB23F), Color(0x1AFF6B57)],
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(chapter.title, style: AppText.display(20, weight: 700)),
                    const SizedBox(height: 2),
                    Text(chapter.subtitle, style: AppText.body(13, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$earned / $maxStars', style: AppText.display(17, weight: 700, color: AppColors.gold)),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 15, color: AppColors.gold),
                      const SizedBox(width: 3),
                      Text('stars', style: AppText.body(11.5, weight: 700, color: AppColors.textMuted)),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: maxStars == 0 ? 0 : earned / maxStars,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.10),
              valueColor: AlwaysStoppedAnimation<Color>(chapter.isPremium && !premium ? AppColors.gold : AppColors.mint),
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelGrid extends StatelessWidget {
  const _LevelGrid({required this.levels, required this.progress, required this.premium, required this.onTap});

  final List<LevelDefinition> levels;
  final PlayerProgress progress;
  final bool premium;
  final void Function(LevelDefinition level, LevelLockReason reason) onTap;

  @override
  Widget build(BuildContext context) {
    if (levels.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text('These levels are not available.', style: AppText.body(14, color: AppColors.textMuted)),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 700 ? 8 : (width >= 540 ? 7 : (width >= 400 ? 5 : 4));
        const spacing = 10.0;
        final tileWidth = ((width - spacing * (columns - 1)) / columns).floorToDouble();
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final level in levels)
              SizedBox(
                width: tileWidth,
                height: tileWidth * 1.12,
                child: _LevelTile(
                  level: level,
                  record: progress.recordFor(level.id),
                  reason: Progression.lockReason(level, progress, isPremium: premium),
                  onTap: () => onTap(level, Progression.lockReason(level, progress, isPremium: premium)),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({required this.level, required this.record, required this.reason, required this.onTap});

  final LevelDefinition level;
  final LevelRecord record;
  final LevelLockReason reason;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final locked = reason != LevelLockReason.none;
    final premiumLocked = reason == LevelLockReason.premium;
    final completed = record.isCompleted;
    final stars = record.stars;

    Gradient? gradient;
    Color border;
    Color numberColor;
    if (locked) {
      gradient = const LinearGradient(colors: [Color(0x14FFFFFF), Color(0x08FFFFFF)]);
      border = premiumLocked ? AppColors.gold.withValues(alpha: 0.45) : const Color(0x1FFFFFFF);
      numberColor = AppColors.textMuted.withValues(alpha: 0.75);
    } else if (completed) {
      gradient = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x4038BDF8), Color(0x2838BDF8)],
      );
      border = AppColors.sky.withValues(alpha: 0.55);
      numberColor = Colors.white;
    } else {
      gradient = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x33FFB23F), Color(0x1FFF6B57)],
      );
      border = AppColors.amber.withValues(alpha: 0.75);
      numberColor = Colors.white;
    }

    final semantic = locked
        ? (premiumLocked ? 'Level ${level.id}, Premium locked' : 'Level ${level.id}, locked')
        : (completed ? 'Level ${level.id}, completed, $stars stars' : 'Level ${level.id}, unlocked');

    return Semantics(
      button: true,
      label: semantic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border, width: completed ? 1.5 : 1.2),
            boxShadow: !locked && !completed
                ? [BoxShadow(color: AppColors.amber.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 5))]
                : null,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (locked)
                        Icon(
                          premiumLocked ? Icons.workspace_premium_rounded : Icons.lock_rounded,
                          size: 24,
                          color: premiumLocked ? AppColors.gold : AppColors.textMuted.withValues(alpha: 0.8),
                        )
                      else
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${level.id}',
                            style: AppText.display(25, weight: 700, color: numberColor),
                          ),
                        ),
                      const SizedBox(height: 4),
                      if (completed)
                        StarRow(stars: stars, size: 12, spacing: 0)
                      else
                        Text(
                          locked ? (premiumLocked ? 'Premium' : 'Locked') : '${level.rows}×${level.cols}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(
                            10.5,
                            weight: 800,
                            color: premiumLocked ? AppColors.gold : AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (completed)
                Positioned(
                  top: 5,
                  right: 5,
                  child: Container(
                    width: 17,
                    height: 17,
                    decoration: const BoxDecoration(color: AppColors.mint, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 12, color: Color(0xFF00382A)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PremiumChapterBody extends StatelessWidget {
  const _PremiumChapterBody({required this.onUnlock});
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      borderColor: AppColors.gold.withValues(alpha: 0.45),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(gradient: AppColors.premiumGradient, shape: BoxShape.circle),
            child: const Icon(Icons.workspace_premium_rounded, size: 40, color: Color(0xFF3A1D00)),
          ),
          const SizedBox(height: 14),
          Text('20 Exclusive Expert Levels', textAlign: TextAlign.center, style: AppText.display(21, weight: 700)),
          const SizedBox(height: 8),
          Text(
            'The Premium Vault holds 120 hand-tuned style boards up to 9×9 with the longest blocking chains in the game. Unlock all of them, plus no ads, unlimited hints and exclusive themes.',
            textAlign: TextAlign.center,
            style: AppText.body(13.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 18),
          GradientButton(
            label: 'Unlock with Premium',
            icon: Icons.workspace_premium_rounded,
            gradient: AppColors.premiumGradient,
            foreground: const Color(0xFF3A1D00),
            onPressed: onUnlock,
          ),
        ],
      ),
    );
  }
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'No levels are available right now. Please reinstall the app to restore the campaign.',
          textAlign: TextAlign.center,
          style: AppText.body(14, color: AppColors.textSecondary),
        ),
      ),
    );
  }
}
