import 'package:arrow_escape/game_engine/puzzle_solver.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arrow_escape/core/app_config.dart';
import 'package:arrow_escape/core/app_services.dart';
import 'package:arrow_escape/core/theme/app_theme.dart';
import 'package:arrow_escape/features/daily/daily_challenge_screen.dart';
import 'package:arrow_escape/features/game/board_geometry.dart';
import 'package:arrow_escape/features/game/game_board_view.dart';
import 'package:arrow_escape/features/game/game_screen.dart';
import 'package:arrow_escape/features/home/home_screen.dart';
import 'package:arrow_escape/features/levels/level_select_screen.dart';
import 'package:arrow_escape/features/onboarding/onboarding_screen.dart';
import 'package:arrow_escape/features/privacy/privacy_policy_screen.dart';
import 'package:arrow_escape/features/rewards/reward_rules.dart';
import 'package:arrow_escape/features/settings/settings_screen.dart';
import 'package:arrow_escape/features/shop/shop_screen.dart';
import 'package:arrow_escape/features/statistics/statistics_screen.dart';
import 'package:arrow_escape/game_engine/level_catalog.dart';
import 'package:arrow_escape/models/entitlement.dart';
import 'package:arrow_escape/models/level_record.dart';
import 'package:arrow_escape/models/player_progress.dart';
import 'package:arrow_escape/repositories/level_repository.dart';
import 'package:arrow_escape/repositories/progress_repository.dart';
import 'package:arrow_escape/repositories/settings_repository.dart';
import 'package:arrow_escape/services/ads/ad_frequency_policy.dart';
import 'package:arrow_escape/services/ads/ads_service.dart';
import 'package:arrow_escape/services/audio/audio_service.dart';
import 'package:arrow_escape/services/billing/billing_service.dart';
import 'package:arrow_escape/services/billing/purchase_verifier.dart';
import 'package:arrow_escape/services/haptics/haptics_service.dart';
import 'package:arrow_escape/services/storage/key_value_store.dart';
import 'package:arrow_escape/state/providers.dart';

class _FakeBilling implements BillingService {
  @override
  Future<bool> init() async => false;
  @override
  bool get isAvailable => false;
  @override
  Stream<BillingEvent> get events => const Stream.empty();
  @override
  Future<List<StoreProduct>> queryProducts() async => const [
        StoreProduct(id: 'premium_monthly', plan: PremiumPlan.monthly, title: 'Monthly', description: r'$3.99/month', price: r'$3.99'),
        StoreProduct(id: 'premium_yearly', plan: PremiumPlan.yearly, title: 'Yearly', description: r'$19.99/year', price: r'$19.99'),
        StoreProduct(id: 'premium_lifetime', plan: PremiumPlan.lifetime, title: 'Lifetime', description: 'One-time', price: r'$39.99'),
      ];
  @override
  Future<bool> buy(PremiumPlan plan) async => false;
  @override
  Future<void> completePurchase(StorePurchase purchase) async {}
  @override
  Future<List<StorePurchase>> restorePurchases() async => const [];
  @override
  Future<void> dispose() async {}
}

PlayerProgress _seedProgress() {
  final now = DateTime.now();
  const stars = [3, 3, 2, 3, 2, 3, 1, 3, 2, 3, 3, 2, 3, 2, 3, 3, 2, 3, 2, 3, 3, 2, 3, 3];
  final levels = <int, LevelRecord>{};
  for (var i = 0; i < stars.length; i++) {
    levels[i + 1] = LevelRecord(stars: stars[i], completions: 1, bestMoves: 8 + i, bestTimeMs: 42000 + i * 1500);
  }
  return PlayerProgress(
    coins: 240,
    hints: 2,
    levels: levels,
    coinsEarnedTotal: 510,
    coinsSpentTotal: 120,
    hintsUsedTotal: 7,
    undosUsed: 12,
    totalTaps: 436,
    totalPlaySeconds: 1480,
    dailyStreak: 4,
    bestDailyStreak: 9,
    lastLoginRewardKey: RewardRules.dateKey(now),
    loginCycleDay: 3,
    onboardingDone: true,
  );
}

Future<AppServices> _services(PlayerProgress progress) async {
  final store = MemoryKeyValueStore();
  await store.setString(LocalProgressRepository.storageKey, jsonEncode(progress.toJson()));
  final settingsStore = MemoryKeyValueStore();
  return AppServices(
    progressRepository: LocalProgressRepository(store),
    settingsRepository: SharedPrefsSettingsRepository(settingsStore),
    levelRepository: const AssetLevelRepository(),
    audio: SilentAudioService(),
    haptics: HapticsService(enabled: false),
    ads: NoopAdsService(),
    billing: _FakeBilling(),
    purchaseVerifier: const PlayStorePurchaseVerifier(),
    adFrequency: AdFrequencyTracker(store),
    cacheStore: store,
    clock: DateTime.now,
    config: const AppConfig(),
  );
}

Future<void> _loadFonts() async {
  const families = {
    'Inter': 'assets/fonts/InterVariable.ttf',
    'Fredoka': 'assets/fonts/Fredoka.ttf',
    'Nunito': 'assets/fonts/Nunito.ttf',
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key)..addFont(rootBundle.load(entry.value));
    await loader.load();
  }
  final iconFile = File(r'J:\tools\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf');
  if (iconFile.existsSync()) {
    final bytes = iconFile.readAsBytesSync();
    final icons = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
    await icons.load();
  }
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/preview/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required AppServices services,
  required LevelCatalog catalog,
  required Widget screen,
  required GlobalKey key,
  Size size = const Size(360, 780),
  Duration extra = const Duration(milliseconds: 500),
}) async {
  tester.view.physicalSize = Size(size.width * 3, size.height * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [
          appServicesProvider.overrideWithValue(services),
          catalogProvider.overrideWithValue(catalog),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: screen,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.runAsync(() => precacheImage(const AssetImage('assets/branding/logo_mark.png'), key.currentContext!));
  await tester.pump();
  await tester.pump(extra);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render previews', (tester) async {
    await tester.runAsync(_loadFonts);
    final catalog = await tester.runAsync(() => const AssetLevelRepository().load());
    final services = await _services(_seedProgress());

    Future<void> shot(String name, Widget screen, {Size size = const Size(360, 780), Duration extra = const Duration(milliseconds: 500)}) async {
      final key = GlobalKey();
      await _pumpScreen(tester, services: services, catalog: catalog!, screen: screen, key: key, size: size, extra: extra);
      await _capture(tester, key, name);
      // Unmount to reset state between screens.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }

    await shot('home', const HomeScreen());
    await shot('levels', const LevelSelectScreen());
    await shot('daily', const DailyChallengeScreen());
    await shot('settings', const SettingsScreen());
    await shot('shop', const ShopScreen());
    await shot('stats', const StatisticsScreen());
    await shot('onboarding', const OnboardingScreen());
    await shot('game', GamePlayScreen(level: catalog!.byId(56)), extra: const Duration(milliseconds: 700));
    await shot('game_small', GamePlayScreen(level: catalog.byId(56)), size: const Size(320, 640), extra: const Duration(milliseconds: 700));
    await shot('game_tablet', GamePlayScreen(level: catalog.byId(56)), size: const Size(800, 1100), extra: const Duration(milliseconds: 700));

    // Pause overlay.
    final key = GlobalKey();
    await _pumpScreen(
      tester,
      services: services,
      catalog: catalog,
      screen: GamePlayScreen(level: catalog.byId(56)),
      key: key,
      extra: const Duration(milliseconds: 600),
    );
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, key, 'pause');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Privacy screen.
    await shot('privacy', const PrivacyPolicyScreen());

    // Home on a small phone.
    await shot('home_small', const HomeScreen(), size: const Size(320, 640));

    // Achievements tab.
    final statsKey = GlobalKey();
    await _pumpScreen(tester, services: services, catalog: catalog, screen: const StatisticsScreen(), key: statsKey);
    await tester.tap(find.textContaining('Achievements'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, statsKey, 'achievements');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Login reward dialog on home.
    final loginServices = await _services(
      _seedProgress().copyWith(
        lastLoginRewardKey: RewardRules.dateKey(DateTime.now().subtract(const Duration(days: 1))),
        loginCycleDay: 2,
      ),
    );
    final loginKey = GlobalKey();
    await _pumpScreen(tester, services: loginServices, catalog: catalog, screen: const HomeScreen(), key: loginKey, extra: const Duration(milliseconds: 700));
    await _capture(tester, loginKey, 'login_dialog');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Out-of-hints sheet.
    final emptyHintsServices = await _services(
      _seedProgress().copyWith(hints: 0, hintRefillKey: RewardRules.dateKey(DateTime.now())),
    );
    final hintKey = GlobalKey();
    await _pumpScreen(tester, services: emptyHintsServices, catalog: catalog, screen: GamePlayScreen(level: catalog.byId(56)), key: hintKey, extra: const Duration(milliseconds: 700));
    await tester.tap(find.byIcon(Icons.lightbulb_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _capture(tester, hintKey, 'hint_sheet');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Tall settings screen + dialogs.
    await shot('settings_full', const SettingsScreen(), size: const Size(360, 1400));
    final settingsKey = GlobalKey();
    await _pumpScreen(tester, services: services, catalog: catalog, screen: const SettingsScreen(), key: settingsKey, size: const Size(360, 1400));
    // Switching to a free theme restyles the whole screen immediately.
    await tester.tap(find.text('Sunrise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, settingsKey, 'settings_sunrise');
    await tester.tap(find.text('Neon'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, settingsKey, 'premium_dialog');
    await tester.tap(find.text('Not now'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Reset progress'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, settingsKey, 'reset_dialog');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Blocked tap (red arrow, lost heart), guide lines, then out of hearts.
    final heartsServices = await _services(_seedProgress());
    final heartsKey = GlobalKey();
    final level = catalog.byId(56);
    await _pumpScreen(tester, services: heartsServices, catalog: catalog, screen: GamePlayScreen(level: level), key: heartsKey, extra: const Duration(milliseconds: 700));
    final rect = tester.getRect(find.byType(GameBoardView));
    final geo = BoardGeometry.compute(rect.size, level.rows, level.cols);
    final blocked = level.puzzle.arrows.firstWhere((a) => !level.puzzle.isArrowFree(a));
    final spot = rect.topLeft + geo.centerOf(blocked.head);
    await tester.tapAt(spot);
    await tester.tap(find.byIcon(Icons.straighten_rounded));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, heartsKey, 'blocked_guides');
    // Re-tapping a waiting arrow is free, so lose the other hearts elsewhere.
    for (final other in level.puzzle.arrows.where((a) => a.id != blocked.id && !level.puzzle.isArrowFree(a)).take(2)) {
      await tester.tapAt(rect.topLeft + geo.centerOf(other.head));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Out of Hearts'), findsOneWidget);
    await _capture(tester, heartsKey, 'out_of_hearts');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Level completed overlay: tap every cell repeatedly until the board clears.
    final completeServices = await _services(_seedProgress());
    final completeKey = GlobalKey();
    final firstLevel = catalog.byId(1);
    await _pumpScreen(tester, services: completeServices, catalog: catalog, screen: GamePlayScreen(level: firstLevel), key: completeKey, extra: const Duration(milliseconds: 700));
    final rect2 = tester.getRect(find.byType(GameBoardView));
    final geo2 = BoardGeometry.compute(rect2.size, firstLevel.rows, firstLevel.cols);
    for (final id in PuzzleSolver.solve(firstLevel.puzzle).order) {
      await tester.tapAt(rect2.topLeft + geo2.centerOf(firstLevel.puzzle.arrowById(id)!.head));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 350));
    for (var i = 0; i < 15 && find.text('Level Complete!').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pump(const Duration(milliseconds: 1400));
    await _capture(tester, completeKey, 'complete');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
