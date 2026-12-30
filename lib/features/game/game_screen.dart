import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/game_theme.dart';
import '../../game_engine/arrow_piece.dart';
import '../../game_engine/daily_challenge.dart';
import '../../game_engine/game_session.dart';
import '../../game_engine/grid_pos.dart';
import '../../game_engine/level_catalog.dart';
import '../../game_engine/level_definition.dart';
import '../../models/player_progress.dart';
import '../../services/ads/ads_service.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptics_service.dart';
import '../../state/providers.dart';
import '../../widgets/buttons.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/guava_lives.dart';
import '../../widgets/heart_lives.dart';
import '../../widgets/pills.dart';
import '../../widgets/themed_background.dart';
import '../levels/progression.dart';
import '../rewards/reward_rules.dart';
import 'board_fx.dart';
import 'game_board_view.dart';
import 'game_controller.dart';

/// Full gameplay screen for a campaign level or a daily challenge.
class GamePlayScreen extends ConsumerStatefulWidget {
  const GamePlayScreen({super.key, this.level, this.challenge})
      : assert((level == null) != (challenge == null), 'Provide exactly one of level or challenge');

  final LevelDefinition? level;
  final DailyChallenge? challenge;

  @override
  ConsumerState<GamePlayScreen> createState() => _GamePlayScreenState();
}

class _GamePlayScreenState extends ConsumerState<GamePlayScreen> with WidgetsBindingObserver {
  late final GameController _controller;
  final BoardFxController _fx = BoardFxController();

  bool _showCompleteOverlay = false;
  bool _showFailedOverlay = false;
  int _starsRevealed = 0;
  bool _adBusy = false;
  bool _hintSheetOpen = false;
  bool _interstitialChecked = false;
  bool _showGuides = false;

  bool get _isDaily => widget.challenge != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final services = ref.read(appServicesProvider);
    final gateway = ref.read(progressProvider.notifier);
    final feedback = _ScreenFeedback(this);
    if (_isDaily) {
      _controller = GameController.daily(
        challenge: widget.challenge!,
        gateway: gateway,
        clock: services.clock,
        feedback: feedback,
      );
    } else {
      _controller = GameController.campaign(
        level: widget.level!,
        gateway: gateway,
        clock: services.clock,
        feedback: feedback,
        tickInterval: const Duration(milliseconds: 250),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _fx.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_controller.phase == GamePhase.playing && !_controller.isPaused) {
        _controller.pause();
      }
    }
  }

  // --- Feedback from the controller -------------------------------------------------

  GameTheme get _theme => ref.read(activeThemeProvider);

  void _handleEscape(ArrowPiece arrow, TapOutcome outcome) {
    final services = ref.read(appServicesProvider);
    final premium = ref.read(premiumActiveProvider);
    final settings = ref.read(settingsProvider);
    _fx.spawnEscape(
      arrow,
      _theme.arrowColor(arrow.colorIndex),
      sparkles: premium && settings.premiumArrowEffects,
    );
    if (!outcome.completed) {
      unawaited(services.audio.playSfx(Sfx.escape));
      unawaited(services.haptics.play(HapticType.light));
    }
  }

  /// A waiting arrow whose path has just cleared leaves on its own, shortly
  /// after the arrow that was in its way.
  void _handleRelease(ArrowPiece arrow, int step) {
    final premium = ref.read(premiumActiveProvider);
    final settings = ref.read(settingsProvider);
    _fx.spawnEscape(
      arrow,
      _theme.arrowColor(arrow.colorIndex),
      sparkles: premium && settings.premiumArrowEffects,
      step: step,
    );
  }

  void _handleBlocked(ArrowPiece arrow, TapOutcome outcome) {
    final services = ref.read(appServicesProvider);
    _fx.spawnBlocked(arrow.id, outcome.blockerId);
    unawaited(services.audio.playSfx(Sfx.error));
    unawaited(services.haptics.play(HapticType.medium));
  }

  void _handleCompleted(int stars) {
    final services = ref.read(appServicesProvider);
    final theme = _theme;
    unawaited(services.audio.playSfx(Sfx.levelComplete));
    unawaited(services.haptics.play(HapticType.heavy));
    _fx.spawnConfetti(
      cols: _controller.session.puzzle.cols,
      colors: [
        ...theme.arrowColors,
        const Color(0xFFFFD166),
        const Color(0xFFFFFFFF),
      ],
    );
    _starsRevealed = 0;
    // Let the last arrow leave the screen before covering it.
    final overlayDelay = math.max(520, _fx.remainingFlight.inMilliseconds);
    Future<void>.delayed(Duration(milliseconds: overlayDelay), () {
      if (!mounted || _controller.phase != GamePhase.completed) return;
      setState(() => _showCompleteOverlay = true);
    });
    for (var i = 0; i < stars; i++) {
      Future<void>.delayed(Duration(milliseconds: overlayDelay + 240 + i * 300), () {
        if (!mounted || _controller.phase != GamePhase.completed) return;
        setState(() => _starsRevealed = i + 1);
        unawaited(services.audio.playSfx(Sfx.star));
      });
    }
    ref.read(progressProvider.notifier).syncDailyState();
  }

  void _handleFailed(GameFailReason reason) {
    final services = ref.read(appServicesProvider);
    unawaited(services.audio.playSfx(Sfx.error));
    unawaited(services.haptics.play(HapticType.heavy));
    Future<void>.delayed(const Duration(milliseconds: 420), () {
      if (!mounted || _controller.phase != GamePhase.failed) return;
      setState(() => _showFailedOverlay = true);
    });
  }

  void _handleUndo(ArrowPiece? restored) {
    final services = ref.read(appServicesProvider);
    if (restored != null) _fx.spawnUndo(restored.id);
    unawaited(services.audio.playSfx(Sfx.undo));
    unawaited(services.haptics.play(HapticType.selection));
  }

  void _handleHint(int arrowId) {
    final services = ref.read(appServicesProvider);
    unawaited(services.audio.playSfx(Sfx.hint));
    unawaited(services.haptics.play(HapticType.selection));
  }

  void _handleResumedWithMoves() {
    final services = ref.read(appServicesProvider);
    setState(() => _showFailedOverlay = false);
    unawaited(services.audio.playSfx(Sfx.unlock));
    unawaited(services.haptics.play(HapticType.medium));
  }

  void _handleResumedWithTime() {
    final services = ref.read(appServicesProvider);
    setState(() => _showFailedOverlay = false);
    unawaited(services.audio.playSfx(Sfx.unlock));
    unawaited(services.haptics.play(HapticType.medium));
  }

  // --- Player actions -------------------------------------------------------------------

  void _onTapCell(GridPos cell) {
    if (_controller.phase != GamePhase.playing || _controller.isPaused) return;
    final outcome = _controller.tapCell(cell);
    if (outcome.status == TapStatus.invalid) {
      // Tapping empty space is silent; tapping is reserved for arrows.
    }
  }

  void _onUndo() {
    if (_controller.undo()) return;
  }

  Future<void> _onHint() async {
    if (_controller.phase != GamePhase.playing || _controller.isPaused) return;
    final result = _controller.requestHint();
    if (result.kind == HintResultKind.noHints) {
      await _showHintSheet();
    }
  }

  Future<void> _confirmRestart() async {
    if (_controller.phase == GamePhase.completed) {
      _restart();
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restart level?'),
        content: Text(
          _isDaily ? 'Your current attempt will be reset. The challenge stays the same.' : 'All arrows return to the board and your move count resets.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Restart')),
        ],
      ),
    );
    if (confirmed == true && mounted) _restart();
  }

  void _restart() {
    _fx.clear();
    _controller.restart();
    setState(() {
      _showCompleteOverlay = false;
      _showFailedOverlay = false;
      _starsRevealed = 0;
      _interstitialChecked = false;
      _adBusy = false;
    });
  }

  void _togglePause() {
    if (_controller.phase != GamePhase.playing) return;
    if (_controller.isPaused) {
      _controller.resume();
    } else {
      _controller.pause();
    }
  }

  void _handleBack() {
    final phase = _controller.phase;
    if (phase == GamePhase.completed) {
      _leaveResult(() => Navigator.of(context).pop());
      return;
    }
    if (phase == GamePhase.failed) {
      Navigator.of(context).pop();
      return;
    }
    if (_controller.isPaused) {
      _controller.resume();
      return;
    }
    _controller.pause();
  }

  // --- Interstitial (only ever shown when leaving a campaign result screen) -------------

  Future<void> _maybeShowInterstitial() async {
    if (_interstitialChecked || _isDaily) return;
    final level = widget.level;
    if (level == null) return;
    _interstitialChecked = true;
    final services = ref.read(appServicesProvider);
    final premium = ref.read(premiumActiveProvider);
    try {
      final now = services.clock();
      final due = await services.adFrequency.shouldShowAfterCompletion(levelId: level.id, now: now, isPremium: premium);
      if (!due) return;
      final result = await services.ads.showInterstitial();
      if (result == InterstitialResult.shown) {
        await services.adFrequency.recordInterstitialShown(services.clock());
      }
    } catch (error) {
      debugPrint('ArrowEscape: interstitial flow failed ($error)');
    }
  }

  void _leaveResult(VoidCallback navigate) {
    unawaited(() async {
      await _maybeShowInterstitial();
      if (!mounted) return;
      navigate();
    }());
  }

  void _goNextLevel() {
    final catalog = ref.read(catalogProvider);
    final level = widget.level;
    if (level == null) return;
    final progress = ref.read(progressProvider);
    final premium = ref.read(premiumActiveProvider);
    final next = Progression.levelAfter(catalog, level.id, progress, isPremium: premium);
    _leaveResult(() {
      if (next == null) {
        Navigator.of(context).pop();
        return;
      }
      ref.read(progressProvider.notifier).recordLevelStarted(next.id);
      Navigator.of(context).pushReplacement(AppRoutes.nextLevelReplacementRoute(next));
    });
  }

  // --- Rewarded ads ---------------------------------------------------------------------

  Future<bool> _runRewarded(Future<void> Function() onReward, {required String unavailableMessage}) async {
    if (_adBusy) return false;
    setState(() => _adBusy = true);
    final services = ref.read(appServicesProvider);
    RewardedAdResult result = RewardedAdResult.unavailable;
    try {
      result = await services.ads.showRewarded();
    } catch (error) {
      debugPrint('ArrowEscape: rewarded ad error ($error)');
    }
    if (result == RewardedAdResult.rewarded) {
      await onReward();
    }
    if (mounted) setState(() => _adBusy = false);
    if (!mounted) return result == RewardedAdResult.rewarded;
    switch (result) {
      case RewardedAdResult.rewarded:
        return true;
      case RewardedAdResult.dismissed:
        _snack('Watch the whole video to earn the reward.');
      case RewardedAdResult.notReady:
      case RewardedAdResult.unavailable:
      case RewardedAdResult.failed:
        _snack(unavailableMessage);
    }
    return false;
  }

  void _snack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  // --- Hint shop sheet -------------------------------------------------------------------

  Future<void> _showHintSheet() async {
    if (_hintSheetOpen) return;
    _hintSheetOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => _HintSheet(
          busy: _adBusy,
          onWatchAd: () async {
            Navigator.of(sheetContext).pop();
            await _runRewarded(() async {
              final granted = ref.read(progressProvider.notifier).grantRewardedHints();
              if (mounted) _snack('+$granted hints added!');
              unawaited(ref.read(appServicesProvider).audio.playSfx(Sfx.coin));
            }, unavailableMessage: 'No video available right now. Please try again shortly.');
          },
          onBuyBundle: () {
            final granted = ref.read(progressProvider.notifier).buyHintsWithCoins(
                  quantity: RewardRules.hintBundleSize,
                  totalCost: RewardRules.hintBundlePriceCoins,
                );
            Navigator.of(sheetContext).pop();
            if (granted) {
              unawaited(ref.read(appServicesProvider).audio.playSfx(Sfx.coin));
              _snack('+${RewardRules.hintBundleSize} hints added!');
            } else {
              _snack('Not enough coins for the bundle.', action: _shopAction());
            }
          },
          onOpenShop: () {
            Navigator.of(sheetContext).pop();
            unawaited(Navigator.of(context).pushNamed('/shop'));
          },
        ),
      );
    } finally {
      _hintSheetOpen = false;
    }
  }

  SnackBarAction _shopAction() => SnackBarAction(
        label: 'Shop',
        textColor: AppColors.amber,
        onPressed: () => unawaited(Navigator.of(context).pushNamed('/shop')),
      );

  // --- Daily continue options -------------------------------------------------------------

  Future<void> _continueWithAd() async {
    if (_controller.failReason == GameFailReason.lives) {
      await _runRewarded(() async {
        _controller.continueWithExtraLife();
      }, unavailableMessage: 'No video available right now. Try again or use coins.');
      return;
    }
    final byTime = _controller.failReason == GameFailReason.time;
    await _runRewarded(() async {
      if (byTime) {
        _controller.continueWithExtraTime(seconds: 30);
      } else {
        _controller.continueWithExtraMoves(moves: RewardRules.continueMoveBonus);
      }
    }, unavailableMessage: 'No video available right now. Try again or use coins.');
  }

  void _continueWithCoins() {
    final byTime = _controller.failReason == GameFailReason.time;
    final progress = ref.read(progressProvider);
    const cost = RewardRules.continueMoveCostCoins;
    if (progress.coins < cost) {
      _snack('You need $cost coins to continue.', action: _shopAction());
      return;
    }
    final paid = ref.read(progressProvider.notifier).spendCoins(cost);
    if (!paid) return;
    unawaited(ref.read(appServicesProvider).audio.playSfx(Sfx.coin));
    if (_controller.failReason == GameFailReason.lives) {
      _controller.continueWithExtraLife();
    } else if (byTime) {
      _controller.continueWithExtraTime(seconds: 30);
    } else {
      _controller.continueWithExtraMoves(moves: RewardRules.continueMoveBonus);
    }
  }

  // --- Build ------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(activeThemeProvider);
    final premium = ref.watch(premiumActiveProvider);
    final settings = ref.watch(settingsProvider);
    final progress = ref.watch(progressProvider);
    final catalog = ref.watch(catalogProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.bgDeep,
        body: ThemedBackground(
          theme: theme,
          child: SafeArea(
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                final session = _controller.session;
                final phase = _controller.phase;
                final playing = phase == GamePhase.playing && !_controller.isPaused;
                return Stack(
                  children: [
                    Column(
                      children: [
                        _buildTopBar(theme, premium),
                        _buildHintLives(progress, premium),
                        _buildInfoBar(progress, session),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: session.completionRatio,
                              minHeight: 6,
                              backgroundColor: Colors.white.withValues(alpha: 0.10),
                              valueColor: AlwaysStoppedAnimation<Color>(theme.arrowColors[2 % theme.arrowColors.length]),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
                            child: GameBoardView(
                              puzzle: session.puzzle,
                              theme: theme,
                              fx: _fx,
                              hintArrowId: _controller.hintArrowId,
                              glossy: premium && settings.premiumGlossyArrows,
                              sparkles: premium && settings.premiumArrowEffects,
                              errorArrowIds: _controller.waitingArrowIds,
                              showGuides: _showGuides,
                              onTapCell: playing ? _onTapCell : null,
                            ),
                          ),
                        ),
                        _buildControls(progress, premium, session),
                      ],
                    ),
                    if (_controller.isPaused && phase == GamePhase.playing)
                      Positioned.fill(
                        child: _PauseOverlay(
                          title: _levelTitle(catalog),
                          subtitle: _levelSubtitle(catalog),
                          soundOn: settings.soundEnabled,
                          musicOn: settings.musicEnabled,
                          onResume: _controller.resume,
                          onRestart: _restart,
                          onToggleSound: () => ref.read(settingsProvider.notifier).setSoundEnabled(!settings.soundEnabled),
                          onToggleMusic: () => ref.read(settingsProvider.notifier).setMusicEnabled(!settings.musicEnabled),
                          onQuit: () => Navigator.of(context).pop(),
                        ),
                      ),
                    if (_showCompleteOverlay && phase == GamePhase.completed)
                      Positioned.fill(child: _buildCompleteOverlay(catalog, progress, premium)),
                    if (_showFailedOverlay && phase == GamePhase.failed)
                      Positioned.fill(child: _buildFailedOverlay(progress, premium)),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  String _levelTitle(LevelCatalog catalog) {
    if (_isDaily) return "Daily Challenge";
    return 'Level ${widget.level!.id}';
  }

  String _levelSubtitle(LevelCatalog catalog) {
    if (_isDaily) return widget.challenge!.title;
    final level = widget.level!;
    for (final chapter in LevelCatalog.chapters) {
      if (level.id >= chapter.fromId && level.id <= chapter.toId) return chapter.title;
    }
    return 'Campaign';
  }

  Widget _buildTopBar(GameTheme theme, bool premium) {
    final catalog = ref.watch(catalogProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 14, 6),
      child: Row(
        children: [
          CircleIconButton(
            icon: _controller.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            semanticLabel: _controller.isPaused ? 'Resume' : 'Pause',
            onPressed: _controller.phase == GamePhase.playing ? _togglePause : () => _handleBack(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _levelTitle(catalog),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(21, weight: 700),
                ),
                Text(
                  _levelSubtitle(catalog),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(12.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (premium) const PremiumBadge(compact: true),
        ],
      ),
    );
  }

  /// Guava hint lives: one fruit fades away for every hint that is spent.
  Widget _buildHintLives(PlayerProgress progress, bool premium) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0x1FFFFFFF)),
          ),
          child: GuavaHintLives(
            hints: progress.hints,
            unlimited: premium,
            slots: RewardRules.freeHintsPerDay,
            iconSize: 29,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoBar(PlayerProgress progress, GameSession session) {
    final pills = <Widget>[];
    if (_isDaily) {
      final movesLeft = session.movesLeft ?? 0;
      final secondsLeft = _controller.displaySeconds;
      final lowTime = secondsLeft <= 10;
      final lowMoves = movesLeft <= 2;
      pills.add(StatPill(
        icon: Icons.directions_run_rounded,
        value: 'Moves $movesLeft',
        accent: lowMoves ? AppColors.danger : AppColors.sky,
        compact: true,
        semanticLabel: '$movesLeft moves left',
      ));
      pills.add(StatPill(
        icon: Icons.timer_rounded,
        value: _formatClock(secondsLeft),
        accent: lowTime ? AppColors.danger : AppColors.violet,
        compact: true,
        semanticLabel: '$secondsLeft seconds left',
      ));
      pills.add(StatPill(
        icon: Icons.grid_view_rounded,
        value: '${session.arrowsRemaining} left',
        accent: AppColors.mint,
        compact: true,
      ));
      final streak = progress.dailyStreak;
      if (streak > 0) {
        pills.add(StatPill(
          icon: Icons.local_fire_department_rounded,
          value: '${streak}d streak',
          accent: AppColors.coral,
          compact: true,
        ));
      }
    } else {
      pills.add(Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x30FFFFFF)),
        ),
        child: Center(
          child: HeartLives(
            lives: session.livesLeft ?? 0,
            slots: math.max(GameController.campaignLives, session.livesLeft ?? 0),
            iconSize: 18,
          ),
        ),
      ));
      pills.add(StatPill(
        icon: Icons.touch_app_rounded,
        value: '${session.movesUsed} taps',
        accent: AppColors.sky,
        compact: true,
        semanticLabel: '${session.movesUsed} taps',
      ));
      pills.add(StatPill(
        icon: Icons.grid_view_rounded,
        value: '${session.arrowsRemaining} left',
        accent: AppColors.mint,
        compact: true,
        semanticLabel: '${session.arrowsRemaining} arrows left',
      ));
    }
    return SizedBox(
      height: 42,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            for (var i = 0; i < pills.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              pills[i],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildControls(PlayerProgress progress, bool premium, GameSession session) {
    final playing = _controller.phase == GamePhase.playing && !_controller.isPaused;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Row(
        children: [
          Expanded(
            child: _ControlButton(
              icon: Icons.undo_rounded,
              label: 'Undo',
              enabled: playing && session.canUndo,
              onTap: _onUndo,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ControlButton(
              icon: Icons.lightbulb_rounded,
              label: premium ? 'Hint' : 'Hint · ${progress.hints}',
              badgeText: premium ? '∞' : null,
              accent: AppColors.amber,
              enabled: playing,
              onTap: () => unawaited(_onHint()),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ControlButton(
              icon: Icons.straighten_rounded,
              label: 'Guides',
              accent: _showGuides ? AppColors.sky : null,
              enabled: playing,
              onTap: () => setState(() => _showGuides = !_showGuides),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ControlButton(
              icon: Icons.refresh_rounded,
              label: 'Restart',
              enabled: _controller.phase == GamePhase.playing && !_controller.isPaused,
              onTap: () => unawaited(_confirmRestart()),
            ),
          ),
        ],
      ),
    );
  }

  // --- Result overlays -----------------------------------------------------------------------

  Widget _buildCompleteOverlay(LevelCatalog catalog, PlayerProgress progressNow, bool premium) {
    final level = widget.level;
    final campaign = _controller.campaignResult;
    final daily = _controller.dailyResult;

    String title;
    String? subtitle;
    final badges = <String>[];
    final chips = <Widget>[];
    Widget? primary;
    List<Widget> secondary = const [];

    if (daily != null) {
      title = progressNow.isDailyCompleted(widget.challenge!.dateKey) ? 'Daily Complete!' : 'Daily Complete!';
      subtitle = widget.challenge!.title;
      chips.add(_StatChip(icon: Icons.touch_app_rounded, label: 'Moves', value: '${daily.movesUsed}'));
      chips.add(_StatChip(icon: Icons.timer_outlined, label: 'Time', value: _formatClock(daily.timeSeconds)));
      chips.add(_StatChip(icon: Icons.local_fire_department_rounded, label: 'Streak', value: '${daily.newStreak}d'));
      primary = GradientButton(
        label: 'Back to Home',
        icon: Icons.home_rounded,
        onPressed: () => Navigator.of(context).pop(),
      );
      secondary = [
        Expanded(
          child: GlassButton(
            label: 'Play Again',
            icon: Icons.replay_rounded,
            onPressed: _restart,
          ),
        ),
      ];
    } else if (campaign != null && level != null) {
      final next = Progression.levelAfter(catalog, level.id, progressNow, isPremium: premium);
      final totalFree = catalog.freeLevelCount;
      if (next == null && campaign.totalStars >= totalFree * 3) {
        title = 'Campaign Mastered!';
        subtitle = 'Every free level cleared with three stars';
      } else if (next == null) {
        title = 'Level Complete!';
        subtitle = 'You finished the free campaign!';
      } else {
        title = 'Level Complete!';
        subtitle = level.id == 1 ? 'Nice! You found the escape.' : null;
      }
      if (campaign.newBestStars && !campaign.firstCompletion) badges.add('New star record');
      if (campaign.newBestTime && !campaign.firstCompletion) badges.add('New best time');
      if (campaign.firstCompletion) badges.add('First clear');
      chips.add(_StatChip(icon: Icons.touch_app_rounded, label: 'Moves', value: '${campaign.movesUsed}'));
      chips.add(_StatChip(icon: Icons.timer_outlined, label: 'Time', value: _formatClock(campaign.timeSeconds)));
      chips.add(_StatChip(icon: Icons.star_rounded, label: 'Best', value: '${math.max(campaign.stars, campaign.previousBestStars)}/3'));
      primary = next != null
          ? GradientButton(
              label: 'Next Level',
              icon: Icons.arrow_forward_rounded,
              onPressed: _goNextLevel,
            )
          : GradientButton(
              label: 'Back to Home',
              icon: Icons.home_rounded,
              onPressed: () => _leaveResult(() => Navigator.of(context).pop()),
            );
      secondary = [
        Expanded(
          child: GlassButton(
            label: 'Replay',
            icon: Icons.replay_rounded,
            onPressed: _restart,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GlassButton(
            label: 'Levels',
            icon: Icons.grid_view_rounded,
            onPressed: () => _leaveResult(() => Navigator.of(context).pop()),
          ),
        ),
      ];
    } else {
      title = 'Complete!';
      primary = GradientButton(label: 'Home', onPressed: () => Navigator.of(context).pop());
    }

    final stars = daily?.stars ?? campaign?.stars ?? 0;
    final coins = daily?.coinsAwarded ?? campaign?.coinsAwarded ?? 0;

    return _OverlayShell(
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        borderColor: AppColors.gold.withValues(alpha: 0.45),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x3DFFFFFF), Color(0x1AFFFFFF)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.display(28, weight: 700, shadows: const [Shadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 3))]),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle, textAlign: TextAlign.center, style: AppText.body(14, color: AppColors.textSecondary)),
            ],
            const SizedBox(height: 16),
            _StarReveal(stars: stars, revealed: _starsRevealed),
            if (badges.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final badge in badges)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.mint.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.mint.withValues(alpha: 0.6)),
                      ),
                      child: Text(badge, style: AppText.body(11.5, weight: 800, color: AppColors.mint)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: chips,
            ),
            const SizedBox(height: 16),
            _CoinRewardBanner(
              coins: coins,
              text: daily != null
                  ? (daily.alreadyRewarded
                      ? 'Reward already claimed today — best result saved'
                      : 'Base ${daily.baseCoins} + Stars ${daily.starBonus} + Streak ${daily.streakBonus}')
                  : (campaign?.firstCompletion ?? true ? 'Coins earned' : 'Replay bonus'),
              alreadyClaimed: daily?.alreadyRewarded ?? false,
            ),
            const SizedBox(height: 20),
            primary,
            if (secondary.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(children: secondary),
            ],
            const SizedBox(height: 2),
          ],
        ),
      ),
    );
  }

  Widget _buildFailedOverlay(PlayerProgress progressNow, bool premium) {
    final reason = _controller.failReason ?? GameFailReason.moves;
    final byTime = reason == GameFailReason.time;
    final byLives = reason == GameFailReason.lives;
    final remaining = _controller.session.arrowsRemaining;
    const cost = RewardRules.continueMoveCostCoins;
    final canAfford = progressNow.coins >= cost;
    final rewardLabel = byLives ? '+1 heart' : (byTime ? '+30 seconds' : '+${RewardRules.continueMoveBonus} moves');
    final icon = byLives
        ? Icons.heart_broken_rounded
        : (byTime ? Icons.hourglass_bottom_rounded : Icons.directions_run_rounded);

    return _OverlayShell(
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        borderColor: AppColors.danger.withValues(alpha: 0.5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.danger, size: 36),
            ),
            const SizedBox(height: 12),
            Text(
              byLives ? 'Out of Hearts' : (byTime ? "Time's Up!" : 'Out of Moves!'),
              textAlign: TextAlign.center,
              style: AppText.display(28, weight: 700),
            ),
            const SizedBox(height: 6),
            Text(
              remaining == 1 ? 'Just 1 arrow left on the board.' : '$remaining arrows left on the board.',
              textAlign: TextAlign.center,
              style: AppText.body(14.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            if (adsEnabled) ...[
              GradientButton(
                label: _adBusy ? 'Loading video…' : 'Watch Ad · $rewardLabel',
                icon: Icons.ondemand_video_rounded,
                gradient: AppColors.mintGradient,
                foreground: const Color(0xFF00382A),
                busy: _adBusy,
                onPressed: _adBusy ? null : () => unawaited(_continueWithAd()),
              ),
              const SizedBox(height: 10),
            ],
            GlassButton(
              label: 'Use $cost coins · $rewardLabel',
              icon: Icons.monetization_on_rounded,
              accent: canAfford ? AppColors.gold : null,
              onPressed: _adBusy ? null : _continueWithCoins,
            ),
            if (!canAfford)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  adsEnabled
                      ? 'You have ${progressNow.coins} coins — watch an ad in the Shop for more.'
                      : 'You have ${progressNow.coins} coins.',
                  textAlign: TextAlign.center,
                  style: AppText.body(12, color: AppColors.textMuted),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: GlassButton(
                    label: 'Restart',
                    icon: Icons.refresh_rounded,
                    onPressed: _adBusy ? null : _restart,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GlassButton(
                    label: 'Quit',
                    icon: Icons.exit_to_app_rounded,
                    onPressed: _adBusy ? null : () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
            if (!premium) ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _adBusy ? null : () => unawaited(Navigator.of(context).pushNamed('/shop')),
                child: Text(
                  'Go Premium for unlimited retries, no ads and unlimited hints',
                  textAlign: TextAlign.center,
                  style: AppText.body(12, weight: 700, color: AppColors.amber, decoration: TextDecoration.underline),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScreenFeedback implements GameFeedback {
  _ScreenFeedback(this._state);
  final _GamePlayScreenState _state;

  @override
  void onEscape(ArrowPiece arrow, TapOutcome outcome) => _state._handleEscape(arrow, outcome);

  @override
  void onBlocked(ArrowPiece arrow, TapOutcome outcome) => _state._handleBlocked(arrow, outcome);

  @override
  void onRelease(ArrowPiece arrow, int step) => _state._handleRelease(arrow, step);

  @override
  void onCompleted(int stars) => _state._handleCompleted(stars);

  @override
  void onFailed(GameFailReason reason) => _state._handleFailed(reason);

  @override
  void onUndo(ArrowPiece? restored) => _state._handleUndo(restored);

  @override
  void onHint(int arrowId) => _state._handleHint(arrowId);

  @override
  void onResumedWithMoves() => _state._handleResumedWithMoves();

  @override
  void onResumedWithTime() => _state._handleResumedWithTime();
}

// --- Small presentation widgets ---------------------------------------------------------

String _formatClock(int totalSeconds) {
  final s = totalSeconds.clamp(0, 359999);
  final m = s ~/ 60;
  final sec = s % 60;
  return '$m:${sec.toString().padLeft(2, '0')}';
}

/// Full-screen dim + blur used behind result dialogs.
class _OverlayShell extends StatelessWidget {
  const _OverlayShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: child),
        );
      },
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: ColoredBox(
          color: const Color(0xB30B0828),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Three result stars that pop in one by one.
class _StarReveal extends StatelessWidget {
  const _StarReveal({required this.stars, required this.revealed});
  final int stars;
  final int revealed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Builder(
            builder: (context) {
              final filled = i < stars;
              final shown = filled && i < revealed;
              final middle = i == 1;
              final size = shown ? (middle ? 74.0 : 62.0) : (middle ? 64.0 : 54.0);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: AnimatedScale(
                  scale: shown ? 1.0 : 0.82,
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.elasticOut,
                  child: Icon(
                    filled ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: size,
                    color: filled
                        ? (shown ? const Color(0xFFFFD166) : const Color(0x55FFD166))
                        : Colors.white24,
                    shadows: shown
                        ? const [Shadow(color: Color(0x99FFB23F), blurRadius: 18)]
                        : null,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.body(10.5, weight: 700, color: AppColors.textMuted)),
              Text(value, style: AppText.display(15, weight: 700)),
            ],
          ),
        ],
      ),
    );
  }
}

class _CoinRewardBanner extends StatelessWidget {
  const _CoinRewardBanner({required this.coins, required this.text, this.alreadyClaimed = false});
  final int coins;
  final String text;
  final bool alreadyClaimed;

  @override
  Widget build(BuildContext context) {
    final showCoins = coins > 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0x1FFFD166),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x4DFFD166)),
      ),
      child: Column(
        children: [
          if (showCoins)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.monetization_on_rounded, color: Color(0xFFFFD166), size: 26),
                const SizedBox(width: 8),
                Text('+$coins', style: AppText.display(24, weight: 700, color: const Color(0xFFFFD166))),
                const SizedBox(width: 8),
                Flexible(child: Text(text, style: AppText.body(12.5, color: AppColors.textSecondary))),
              ],
            )
          else
            Text(text, textAlign: TextAlign.center, style: AppText.body(12.5, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

/// Tactile pill button used in the gameplay control bar.
class _ControlButton extends StatefulWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.accent,
    this.badgeText,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final Color? accent;
  final String? badgeText;

  @override
  State<_ControlButton> createState() => _ControlButtonState();
}

class _ControlButtonState extends State<_ControlButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final enabled = widget.enabled;
    final fg = enabled ? (accent ?? Colors.white) : Colors.white30;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: () => setState(() => _down = false),
      onTap: enabled ? widget.onTap : null,
      child: AnimatedScale(
        scale: _down ? 0.95 : 1,
        duration: const Duration(milliseconds: 90),
        child: Container(
          height: 62,
          decoration: BoxDecoration(
            color: accent != null && enabled ? accent.withValues(alpha: 0.24) : const Color(0x22FFFFFF),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: accent != null && enabled ? accent.withValues(alpha: 0.7) : const Color(0x33FFFFFF),
              width: 1.2,
            ),
            boxShadow: accent != null && enabled
                ? [BoxShadow(color: accent.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 5))]
                : null,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, color: fg, size: 25),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.display(12.5, weight: 600, color: fg),
                    ),
                  ),
                ],
              ),
              if (widget.badgeText != null)
                Positioned(
                  top: 6,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: accent ?? AppColors.amber, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      widget.badgeText!,
                      style: AppText.display(11, weight: 700, color: const Color(0xFF2B1600)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({
    required this.title,
    required this.subtitle,
    required this.soundOn,
    required this.musicOn,
    required this.onResume,
    required this.onRestart,
    required this.onToggleSound,
    required this.onToggleMusic,
    required this.onQuit,
  });

  final String title;
  final String subtitle;
  final bool soundOn;
  final bool musicOn;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onToggleSound;
  final VoidCallback onToggleMusic;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    return _OverlayShell(
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: AppColors.amber.withValues(alpha: 0.18), shape: BoxShape.circle),
              child: const Icon(Icons.pause_rounded, size: 36, color: AppColors.amber),
            ),
            const SizedBox(height: 12),
            Text('Paused', style: AppText.display(28, weight: 700)),
            const SizedBox(height: 2),
            Text('$title · $subtitle', textAlign: TextAlign.center, style: AppText.body(13.5, color: AppColors.textSecondary)),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _QuickToggle(icon: soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded, label: 'Sound', on: soundOn, onTap: onToggleSound),
                const SizedBox(width: 12),
                _QuickToggle(icon: musicOn ? Icons.music_note_rounded : Icons.music_off_rounded, label: 'Music', on: musicOn, onTap: onToggleMusic),
              ],
            ),
            const SizedBox(height: 18),
            GradientButton(label: 'Resume', icon: Icons.play_arrow_rounded, onPressed: onResume),
            const SizedBox(height: 10),
            GlassButton(label: 'Restart', icon: Icons.refresh_rounded, onPressed: onRestart),
            const SizedBox(height: 10),
            GlassButton(label: 'Quit', icon: Icons.exit_to_app_rounded, onPressed: onQuit),
          ],
        ),
      ),
    );
  }
}

class _QuickToggle extends StatelessWidget {
  const _QuickToggle({required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: on ? AppColors.mint.withValues(alpha: 0.18) : const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? AppColors.mint.withValues(alpha: 0.65) : const Color(0x33FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: on ? AppColors.mint : AppColors.textMuted),
            const SizedBox(width: 6),
            Text(label, style: AppText.display(13, weight: 600, color: on ? AppColors.mint : AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet shown when a free player runs out of hints.
class _HintSheet extends ConsumerWidget {
  const _HintSheet({required this.busy, required this.onWatchAd, required this.onBuyBundle, required this.onOpenShop});
  final bool busy;
  final VoidCallback onWatchAd;
  final VoidCallback onBuyBundle;
  final VoidCallback onOpenShop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final premium = ref.watch(premiumActiveProvider);
    final coins = ref.watch(progressProvider.select((p) => p.coins));
    final canBuy = coins >= RewardRules.hintBundlePriceCoins;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          color: const Color(0xF2302672),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: AppColors.amber.withValues(alpha: 0.2), shape: BoxShape.circle),
                child: const Icon(Icons.lightbulb_rounded, color: AppColors.amber, size: 32),
              ),
              const SizedBox(height: 10),
              Text('Out of hints', style: AppText.display(22, weight: 700)),
              const SizedBox(height: 4),
              Text(
                'Free hints refill to ${RewardRules.freeHintsPerDay} every day. Need one now?',
                textAlign: TextAlign.center,
                style: AppText.body(13.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              if (adsEnabled) ...[
                GradientButton(
                  label: 'Watch Ad · +${RewardRules.rewardedHints} hints',
                  icon: Icons.ondemand_video_rounded,
                  gradient: AppColors.mintGradient,
                  foreground: const Color(0xFF00382A),
                  busy: busy,
                  onPressed: busy ? null : onWatchAd,
                ),
                const SizedBox(height: 10),
              ],
              GlassButton(
                label: 'Buy ${RewardRules.hintBundleSize} hints · ${RewardRules.hintBundlePriceCoins} coins',
                icon: Icons.monetization_on_rounded,
                accent: canBuy ? AppColors.gold : null,
                onPressed: busy ? null : onBuyBundle,
              ),
              if (!canBuy)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('You have $coins coins.', style: AppText.body(12, color: AppColors.textMuted)),
                ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(onPressed: onOpenShop, child: const Text('Open Shop')),
                  if (!premium)
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        unawaited(Navigator.of(context).pushNamed('/shop'));
                      },
                      child: const Text('Go Premium'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
