import 'package:material_ui/material_ui.dart';

import '../../features/daily/daily_challenge_screen.dart';
import '../../features/game/game_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/levels/level_select_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/privacy/privacy_policy_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/shop/shop_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/statistics/statistics_screen.dart';
import '../../game_engine/daily_challenge.dart';
import '../../game_engine/level_definition.dart';

/// Named routes of the app (plain Navigator + custom page transitions).
abstract final class AppRoutes {
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String home = '/home';
  static const String levels = '/levels';
  static const String game = '/game';
  static const String daily = '/daily';
  static const String settings = '/settings';
  static const String shop = '/shop';
  static const String statistics = '/statistics';
  static const String privacy = '/privacy';

  /// Route for a campaign level.
  static Route<dynamic> gameRoute(LevelDefinition level) => AppPageRoute<void>(
        settings: RouteSettings(name: game, arguments: level),
        page: GamePlayScreen(level: level),
        transition: AppTransition.push,
      );

  /// Route that starts a daily challenge immediately.
  static Route<dynamic> dailyPlayRoute(DailyChallenge challenge) => AppPageRoute<void>(
        settings: const RouteSettings(name: 'daily_play'),
        page: GamePlayScreen(challenge: challenge),
        transition: AppTransition.push,
      );

  /// Route used by the result overlay to move to the next campaign level.
  static Route<dynamic> nextLevelReplacementRoute(LevelDefinition level) => AppPageRoute<void>(
        settings: RouteSettings(name: game, arguments: level),
        page: GamePlayScreen(level: level),
        transition: AppTransition.push,
      );
}

enum AppTransition { fade, push, result }

/// Page route with a consistent, lightweight transition per navigation intent.
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required this.settings, required Widget page, this.transition = AppTransition.fade})
      : super(
          transitionDuration: Duration(milliseconds: transition == AppTransition.fade ? 260 : 340),
          reverseTransitionDuration: const Duration(milliseconds: 240),
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            switch (transition) {
              case AppTransition.fade:
                return FadeTransition(opacity: curved, child: child);
              case AppTransition.push:
              case AppTransition.result:
                return FadeTransition(
                  opacity: curved,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0.08, 0), end: Offset.zero).animate(curved),
                    child: child,
                  ),
                );
            }
          },
        );

  @override
  final RouteSettings settings;
  final AppTransition transition;
}

/// Builds routes from names; also resolves unknown routes to the home screen
/// so a bad deep link can never strand the player on an empty screen.
Route<dynamic>? onGenerateAppRoute(RouteSettings settings) {
  final Widget page;
  switch (settings.name) {
    case AppRoutes.splash:
      page = const SplashScreen();
    case AppRoutes.onboarding:
      page = const OnboardingScreen();
    case AppRoutes.home:
      page = const HomeScreen();
    case AppRoutes.levels:
      page = const LevelSelectScreen();
    case AppRoutes.game:
      final level = settings.arguments;
      if (level is! LevelDefinition) return _fallback(settings);
      page = GamePlayScreen(level: level);
    case AppRoutes.daily:
      page = const DailyChallengeScreen();
    case AppRoutes.settings:
      page = const SettingsScreen();
    case AppRoutes.shop:
      page = const ShopScreen();
    case AppRoutes.statistics:
      page = const StatisticsScreen();
    case AppRoutes.privacy:
      page = const PrivacyPolicyScreen();
    default:
      return _fallback(settings);
  }
  return AppPageRoute<void>(settings: settings, page: page, transition: AppTransition.fade);
}

Route<dynamic> _fallback(RouteSettings settings) => AppPageRoute<void>(
      settings: RouteSettings(name: settings.name, arguments: settings.arguments),
      page: const HomeScreen(),
      transition: AppTransition.fade,
    );
