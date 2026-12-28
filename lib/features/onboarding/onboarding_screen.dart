import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/game_theme.dart';
import '../../game_engine/level_catalog.dart';
import '../../game_engine/puzzle.dart';
import '../../game_engine/puzzle_solver.dart';
import '../../services/audio/audio_service.dart';
import '../../state/providers.dart';
import '../../widgets/buttons.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/star_row.dart';
import '../../widgets/themed_background.dart';
import '../game/game_board_view.dart';

class _OnboardingPage {
  const _OnboardingPage({required this.title, required this.body, required this.puzzle, this.highlightFree = false, this.showStars = false});
  final String title;
  final String body;
  final Puzzle puzzle;
  final bool highlightFree;
  final bool showStars;
}

/// Three illustrated pages explaining the rules, shown once on first launch.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _index = 0;

  List<_OnboardingPage> _pages(LevelCatalog catalog) {
    Puzzle puzzleFor(int id) {
      if (catalog.contains(id)) return catalog.byId(id).puzzle;
      return Puzzle.empty(rows: 4, cols: 4);
    }

    final demoOne = puzzleFor(7);
    final demoTwo = puzzleFor(24);
    final demoThree = puzzleFor(30);
    return [
      _OnboardingPage(
        title: 'Tap arrows to set them free',
        body: 'Every arrow wants to fly the way it points. If the path from its tip to the edge of the board is clear, one tap sends it soaring.',
        puzzle: demoOne,
        highlightFree: true,
      ),
      _OnboardingPage(
        title: 'Clear the blockers first',
        body: "Arrows can't pass through each other. Free the arrows that have an open path, and new escape routes will open up for the rest.",
        puzzle: demoTwo,
        highlightFree: true,
      ),
      _OnboardingPage(
        title: 'Plan ahead for three stars',
        body: 'Finish without hints and with just a couple of blocked taps to earn three stars. Stuck? Hints, undo and restart are always one tap away.',
        puzzle: demoThree,
        showStars: true,
      ),
    ];
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _finish() {
    ref.read(progressProvider.notifier).markOnboardingDone();
    unawaited(ref.read(appServicesProvider).audio.playSfx(Sfx.click));
    Navigator.of(context).pushReplacementNamed(AppRoutes.home);
  }

  void _next(int lastIndex) {
    unawaited(ref.read(appServicesProvider).audio.playSfx(Sfx.click));
    if (_index >= lastIndex) {
      _finish();
    } else {
      unawaited(_pageController.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final theme = ref.watch(activeThemeProvider);
    final pages = _pages(catalog);
    final lastIndex = pages.length - 1;

    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: ThemedBackground(
        theme: theme,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
                child: Row(
                  children: [
                    const Spacer(),
                    TextButton(
                      onPressed: _finish,
                      child: Text('Skip', style: AppText.display(15, weight: 600, color: AppColors.textSecondary)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: pages.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => _OnboardingPageView(
                    page: pages[i],
                    theme: theme,
                    highlightArrowId: pages[i].highlightFree ? _firstFree(pages[i].puzzle) : null,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < pages.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _index ? 26 : 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: i == _index ? AppColors.amber : Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: GradientButton(
                        label: _index >= lastIndex ? 'Start Playing' : 'Next',
                        icon: _index >= lastIndex ? Icons.play_arrow_rounded : null,
                        trailing: _index >= lastIndex ? null : const Icon(Icons.arrow_forward_rounded, color: Color(0xFF2B1600)),
                        onPressed: () => _next(lastIndex),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int? _firstFree(Puzzle puzzle) {
    final solution = PuzzleSolver.solve(puzzle).order;
    final free = puzzle.freeArrowIds();
    for (final id in solution) {
      if (free.contains(id)) return id;
    }
    return free.isEmpty ? null : free.first;
  }
}

class _OnboardingPageView extends StatelessWidget {
  const _OnboardingPageView({required this.page, required this.theme, this.highlightArrowId});

  final _OnboardingPage page;
  final GameTheme theme;
  final int? highlightArrowId;

  @override
  Widget build(BuildContext context) {
    final rows = page.puzzle.rows;
    final cols = page.puzzle.cols;
    final aspect = cols / rows;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxArtHeight = (constraints.maxHeight * 0.56).clamp(160.0, 360.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 420, maxHeight: maxArtHeight),
                    child: AspectRatio(
                      aspectRatio: aspect.clamp(0.85, 1.35),
                      child: GlassCard(
                        padding: const EdgeInsets.all(8),
                        radius: 28,
                        color: const Color(0x1FFFFFFF),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            StaticBoardPreview(
                              puzzle: page.puzzle,
                              theme: theme,
                              hintArrowId: highlightArrowId,
                              glossy: false,
                            ),
                            if (page.showStars)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 6,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xD91A1248),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(color: const Color(0x55FFD166)),
                                    ),
                                    child: const StarRow(stars: 3, size: 24, spacing: 1.5),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Text(
                    page.title,
                    textAlign: TextAlign.center,
                    style: AppText.display(25, weight: 700),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Text(
                    page.body,
                    textAlign: TextAlign.center,
                    style: AppText.body(14.5, color: AppColors.textSecondary, height: 1.45),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }
}
