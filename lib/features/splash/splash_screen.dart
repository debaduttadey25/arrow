import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/game_theme.dart';
import '../../state/providers.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/themed_background.dart';

/// Branded launch screen. Warms up session state (store entitlement refresh,
/// daily hint refill) while the logo animates, then routes to onboarding or
/// the main menu.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _titleFade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.62, curve: Curves.easeOutBack)));
    _logoFade = CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.35, curve: Curves.easeOut));
    _titleSlide = Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.30, 0.80, curve: Curves.easeOutCubic)));
    _titleFade = CurvedAnimation(parent: _controller, curve: const Interval(0.30, 0.72, curve: Curves.easeOut));
    _controller.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _warmUp());
    unawaited(_boot());
  }

  Future<void> _warmUp() async {
    if (!mounted) return;
    ref.read(progressProvider.notifier).syncDailyState();
    try {
      // Warm the daily challenge (deterministic puzzle generation) off the
      // first home frame, then reconcile store purchases with Google Play.
      ref.read(dailyChallengeProvider);
      await ref.read(entitlementProvider.notifier).refresh();
      // Load localised prices in the background so the shop opens instantly.
      unawaited(ref.read(entitlementProvider.notifier).loadProducts());
    } catch (error) {
      debugPrint('ArrowEscape: startup refresh failed ($error)');
    }
  }

  Future<void> _boot() async {
    await Future<void>.delayed(const Duration(milliseconds: 1750));
    if (!mounted) return;
    final done = ref.read(progressProvider).onboardingDone;
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(done ? AppRoutes.home : AppRoutes.onboarding);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: ThemedBackground(
        theme: GameThemes.midnight,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: _logoFade,
                child: ScaleTransition(
                  scale: _logoScale,
                  child: const BrandLogo(size: 156, glow: true),
                ),
              ),
              const SizedBox(height: 26),
              FadeTransition(
                opacity: _titleFade,
                child: SlideTransition(
                  position: _titleSlide,
                  child: Column(
                    children: [
                      ShaderMask(
                        shaderCallback: (rect) => AppColors.primaryGradient.createShader(rect),
                        blendMode: BlendMode.srcIn,
                        child: Text(
                          'ARROW ESCAPE',
                          textAlign: TextAlign.center,
                          style: AppText.display(40, weight: 700, color: Colors.white, letterSpacing: 2.2),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Clear the path. Set them free.',
                        style: AppText.body(15.5, weight: 700, color: AppColors.textSecondary),
                      ),
                    ],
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
