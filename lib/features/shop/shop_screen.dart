import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/entitlement.dart';
import '../../services/ads/ads_service.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptics_service.dart';
import '../../state/entitlement_controller.dart';
import '../../state/providers.dart';
import '../../widgets/buttons.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/pills.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/themed_background.dart';
import '../rewards/reward_rules.dart';

/// Premium subscriptions, coin/hint packs and rewarded video offers.
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  bool _adBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final entitlement = ref.read(entitlementProvider);
      if (entitlement.products.isEmpty && !entitlement.productsLoading) {
        unawaited(ref.read(entitlementProvider.notifier).loadProducts());
      }
    });
  }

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

  void _retryProducts() {
    _click();
    unawaited(ref.read(entitlementProvider.notifier).refresh());
    unawaited(ref.read(entitlementProvider.notifier).loadProducts());
  }

  void _buy(PremiumPlan plan) {
    _click();
    unawaited(ref.read(entitlementProvider.notifier).purchase(plan));
  }

  void _restore() {
    _click();
    unawaited(ref.read(entitlementProvider.notifier).restorePurchases());
  }

  Future<void> _watchRewarded({required bool forHints}) async {
    if (_adBusy) return;
    _click();
    final services = ref.read(appServicesProvider);
    setState(() => _adBusy = true);
    final result = await services.ads.showRewarded();
    if (!mounted) return;
    setState(() => _adBusy = false);
    switch (result) {
      case RewardedAdResult.rewarded:
        if (forHints) {
          final granted = ref.read(progressProvider.notifier).grantRewardedHints();
          unawaited(services.audio.playSfx(Sfx.coin));
          _snack('+$granted hints added to your wallet!');
        } else {
          final granted = ref.read(progressProvider.notifier).grantRewardedCoins();
          unawaited(services.audio.playSfx(Sfx.coin));
          _snack('+$granted coins added to your wallet!');
        }
      case RewardedAdResult.dismissed:
        _snack('Watch the whole video to earn the reward.');
      case RewardedAdResult.notReady:
      case RewardedAdResult.unavailable:
        _snack('No rewarded video is available right now. Please try again shortly.');
      case RewardedAdResult.failed:
        _snack('The video could not be shown. Please try again.');
    }
  }

  void _buyHint({required int quantity, required int cost}) {
    _click();
    final ok = ref.read(progressProvider.notifier).buyHintsWithCoins(quantity: quantity, totalCost: cost);
    if (!ok) {
      unawaited(ref.read(appServicesProvider).audio.playSfx(Sfx.error));
      _snack('Not enough coins. You need $cost coins for this.');
      return;
    }
    unawaited(ref.read(appServicesProvider).audio.playSfx(Sfx.coin));
    _snack('$quantity hint${quantity == 1 ? '' : 's'} added!');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(entitlementProvider);
    final premium = ref.watch(premiumActiveProvider);
    final progress = ref.watch(progressProvider);
    final clock = ref.watch(appServicesProvider).clock;
    final now = clock();
    final entitlement = state.entitlement;
    final active = entitlement.isActiveAt(now);

    ref.listen<PurchaseMessage?>(
      entitlementProvider.select((s) => s.lastMessage),
      (previous, next) {
        if (next == null || previous?.id == next.id) return;
        _snack(next.text);
        ref.read(entitlementProvider.notifier).clearMessage();
      },
    );

    return ThemedScaffold(
      body: Column(
        children: [
          const ScreenHeader(title: 'Shop', subtitle: 'Premium, coins and hints'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PremiumHero(active: active),
                      const SizedBox(height: 14),
                      if (active && entitlement.plan != null)
                        _ActiveEntitlementCard(entitlement: entitlement, now: now)
                      else
                        _buildPlans(state),
                      const SizedBox(height: 12),
                      GlassButton(
                        label: state.restoreInProgress ? 'Restoring…' : 'Restore purchases',
                        icon: Icons.restore_rounded,
                        onPressed: state.restoreInProgress ? null : _restore,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Purchases are processed securely by Google Play. Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period and can be managed in the Play Store.',
                        textAlign: TextAlign.center,
                        style: AppText.body(11.5, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 22),
                      _SectionTitle('Coins & hints'),
                      GlassCard(
                        radius: 22,
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: CoinPill(showPlus: false)),
                                const SizedBox(width: 8),
                                Expanded(child: HintPill(showPlus: false)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              premium
                                  ? 'Premium: unlimited hints and no ads — you never need to buy or watch for hints.'
                                  : 'Watch a short video or spend coins. ${RewardRules.freeHintsPerDay} hints also refill for free every day.',
                              style: AppText.body(12, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _OfferCard(
                                    icon: Icons.monetization_on_rounded,
                                    color: AppColors.gold,
                                    title: '+${RewardRules.rewardedCoins} coins',
                                    subtitle: 'Watch a video',
                                    busy: _adBusy,
                                    onTap: premium ? null : () => unawaited(_watchRewarded(forHints: false)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _OfferCard(
                                    icon: Icons.lightbulb_rounded,
                                    color: AppColors.amber,
                                    title: premium ? 'Unlimited' : '+${RewardRules.rewardedHints} hints',
                                    subtitle: premium ? 'Included in Premium' : 'Watch a video',
                                    busy: _adBusy,
                                    onTap: premium ? null : () => unawaited(_watchRewarded(forHints: true)),
                                  ),
                                ),
                              ],
                            ),
                            if (!premium) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _OfferCard(
                                      icon: Icons.add_circle_rounded,
                                      color: AppColors.mint,
                                      title: '1 hint',
                                      subtitle: '${RewardRules.hintPriceCoins} coins',
                                      onTap: progress.coins >= RewardRules.hintPriceCoins
                                          ? () => _buyHint(quantity: 1, cost: RewardRules.hintPriceCoins)
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _OfferCard(
                                      icon: Icons.library_add_rounded,
                                      color: AppColors.sky,
                                      title: '${RewardRules.hintBundleSize} hints',
                                      subtitle: '${RewardRules.hintBundlePriceCoins} coins · best value',
                                      onTap: progress.coins >= RewardRules.hintBundlePriceCoins
                                          ? () => _buyHint(
                                                quantity: RewardRules.hintBundleSize,
                                                cost: RewardRules.hintBundlePriceCoins,
                                              )
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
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

  Widget _buildPlans(EntitlementState state) {
    if (state.productsLoading && state.products.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.products.isEmpty) {
      return GlassCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        borderColor: AppColors.amber.withValues(alpha: 0.35),
        child: Column(
          children: [
            Icon(
              state.productsError != null ? Icons.cloud_off_rounded : Icons.storefront_rounded,
              size: 34,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              state.productsError ?? 'Loading plans from Google Play…',
              textAlign: TextAlign.center,
              style: AppText.body(13.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            GradientButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              height: 46,
              fontSize: 15,
              gradient: AppColors.premiumGradient,
              foreground: const Color(0xFF3A1D00),
              onPressed: state.productsLoading ? null : _retryProducts,
            ),
          ],
        ),
      );
    }

    const order = [PremiumPlan.monthly, PremiumPlan.yearly, PremiumPlan.lifetime];
    final busyPlan = state.busyPlan;
    return Column(
      children: [
        for (final plan in order)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildPlanCard(plan, state.productFor(plan), busyPlan),
          ),
        if (state.productsError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              state.productsError!,
              textAlign: TextAlign.center,
              style: AppText.body(12, color: AppColors.coral),
            ),
          ),
      ],
    );
  }

  Widget _buildPlanCard(PremiumPlan plan, StoreProduct? product, PremiumPlan? busyPlan) {
    final isYearly = plan == PremiumPlan.yearly;
    final isLifetime = plan == PremiumPlan.lifetime;
    final busy = busyPlan == plan;
    final disabled = busyPlan != null || product == null;
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      borderColor: isYearly ? AppColors.gold.withValues(alpha: 0.7) : null,
      gradient: isYearly
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0x33FFB23F), Color(0x14FF6B57)],
            )
          : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: isYearly ? AppColors.premiumGradient : null,
              color: isYearly ? null : AppColors.violetGradient.colors.first.withValues(alpha: 0.35),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isLifetime
                  ? Icons.all_inclusive_rounded
                  : (isYearly ? Icons.workspace_premium_rounded : Icons.calendar_month_rounded),
              size: 23,
              color: isYearly ? const Color(0xFF3A1D00) : Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(plan.title, style: AppText.display(17, weight: 700)),
                    ),
                    if (isYearly) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'BEST VALUE',
                          style: AppText.body(9.5, weight: 900, color: const Color(0xFF3A1D00)),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  plan.tagline,
                  style: AppText.body(12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                product?.price ?? '—',
                style: AppText.display(17, weight: 700, color: isYearly ? const Color(0xFFFFE7B0) : Colors.white),
              ),
              const SizedBox(height: 1),
              Text(
                plan.periodLabel,
                style: AppText.body(10.5, weight: 700, color: AppColors.textMuted),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: 92,
                child: GradientButton(
                  label: busy ? '' : 'Get',
                  busy: busy,
                  height: 36,
                  fontSize: 14,
                  radius: 12,
                  gradient: isYearly ? AppColors.premiumGradient : AppColors.primaryGradient,
                  foreground: const Color(0xFF3A1D00),
                  onPressed: disabled ? null : () => _buy(plan),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PremiumHero extends StatelessWidget {
  const _PremiumHero({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      borderColor: AppColors.amber.withValues(alpha: 0.55),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x38FFB23F), Color(0x14FF6B57)],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(gradient: AppColors.premiumGradient, shape: BoxShape.circle),
                child: const Icon(Icons.workspace_premium_rounded, size: 32, color: Color(0xFF3A1D00)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active ? 'You are Premium' : 'Arrow Escape Premium',
                      style: AppText.display(21, weight: 700, color: const Color(0xFFFFF1D6)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      active ? 'Every benefit below is unlocked.' : 'Play calmer. Think deeper.',
                      style: AppText.body(13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              _Benefit(icon: Icons.block_rounded, label: 'No ads'),
              _Benefit(icon: Icons.lightbulb_rounded, label: 'Unlimited hints'),
              _Benefit(icon: Icons.grid_view_rounded, label: '20 Vault levels'),
              _Benefit(icon: Icons.palette_rounded, label: '4 premium themes'),
              _Benefit(icon: Icons.auto_awesome_rounded, label: 'Sparkle & glossy arrows'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.gold),
          const SizedBox(width: 5),
          Text(label, style: AppText.body(12, weight: 700, color: Colors.white)),
        ],
      ),
    );
  }
}

class _ActiveEntitlementCard extends StatelessWidget {
  const _ActiveEntitlementCard({required this.entitlement, required this.now});
  final PremiumEntitlement entitlement;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final plan = entitlement.plan ?? PremiumPlan.lifetime;
    final expiry = entitlement.expiresAt;
    final sourceText = switch (entitlement.source) {
      EntitlementSource.playStore => entitlement.serverVerified
          ? 'Verified with Google Play and our server'
          : 'Verified with Google Play',
      EntitlementSource.cache => 'Offline grace period — will re-check with Google Play',
      EntitlementSource.none => 'Not active',
    };
    String expiryText;
    if (plan == PremiumPlan.lifetime || expiry == null) {
      expiryText = 'Lifetime access — never expires';
    } else {
      final days = expiry.difference(now).inHours;
      final date = '${expiry.year}-${expiry.month.toString().padLeft(2, '0')}-${expiry.day.toString().padLeft(2, '0')}';
      expiryText = days <= 48
          ? 'Renews or ends around $date'
          : 'Active until $date';
    }
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      borderColor: AppColors.mint.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_rounded, color: AppColors.mint, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${plan.title} Premium is active',
                  style: AppText.display(17, weight: 700),
                ),
              ),
              const PremiumBadge(compact: true),
            ],
          ),
          const SizedBox(height: 10),
          Text(expiryText, style: AppText.body(13.5, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(sourceText, style: AppText.body(12, color: AppColors.textMuted)),
          if (!entitlement.isLifetime) ...[
            const SizedBox(height: 10),
            Text(
              'To switch plans or cancel, open the Google Play Store app → Payments & subscriptions → Subscriptions. Changes are picked up automatically the next time the app checks your purchases.',
              style: AppText.body(12, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$title, $subtitle',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withValues(alpha: 0.45)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: color),
                  )
                else
                  Icon(icon, color: color, size: 24),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(title, style: AppText.display(14.5, weight: 700)),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(11, weight: 700, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: AppText.body(11.5, weight: 800, color: AppColors.textMuted).copyWith(letterSpacing: 1.2),
      ),
    );
  }
}
