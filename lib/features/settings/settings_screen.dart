import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/game_theme.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics/haptics_service.dart';
import '../../state/entitlement_controller.dart';
import '../../state/providers.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/themed_background.dart';
import '../rewards/reward_rules.dart';

/// Sound, haptics, themes, premium perks, privacy options and account tools.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool? _privacyOptionsRequired;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ads = ref.read(appServicesProvider).ads;
      final required = await ads.isPrivacyOptionsRequired();
      if (mounted) setState(() => _privacyOptionsRequired = required);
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

  void _selectTheme(GameTheme theme, bool premium) {
    final applied = ref.read(settingsProvider.notifier).selectTheme(theme.id, isPremium: premium);
    if (applied) {
      _click();
      return;
    }
    _click();
    unawaited(_showPremiumDialog('${theme.name} is a Premium theme. Unlock it along with every other premium benefit.'));
  }

  Future<void> _showPremiumDialog(String message) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.workspace_premium_rounded, color: AppColors.gold, size: 38),
        title: const Text('Premium feature'),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('See Premium')),
        ],
      ),
    );
    if (go == true && mounted) unawaited(Navigator.of(context).pushNamed(AppRoutes.shop));
  }

  void _restore() {
    _click();
    unawaited(ref.read(entitlementProvider.notifier).restorePurchases());
  }

  void _openPrivacyOptions() {
    _click();
    unawaited(ref.read(appServicesProvider).ads.showPrivacyOptions());
  }

  Future<void> _resetProgress() async {
    _click();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 38),
        title: const Text('Reset progress?'),
        content: const Text(
          'This erases your campaign progress, stars, coins, hints, achievements and daily results on this device. Premium purchases are kept by Google Play and can be restored any time.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset everything'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    ref.read(progressProvider.notifier).resetProgress();
    _snack('Progress reset. A fresh start awaits!');
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final premium = ref.watch(premiumActiveProvider);
    final entitlementState = ref.watch(entitlementProvider);
    final config = ref.watch(appServicesProvider).config;

    ref.listen<PurchaseMessage?>(
      entitlementProvider.select((s) => s.lastMessage),
      (previous, next) {
        if (next == null || previous?.id == next.id) return;
        _snack(next.text);
        ref.read(entitlementProvider.notifier).clearMessage();
      },
    );

    final restoring = entitlementState.restoreInProgress || entitlementState.refreshing;

    return ThemedScaffold(
      body: Column(
        children: [
          const ScreenHeader(title: 'Settings', subtitle: 'Make the game yours'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionTitle('Audio & feedback'),
                      GlassCard(
                        radius: 22,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        child: Column(
                          children: [
                            _SwitchRow(
                              icon: Icons.volume_up_rounded,
                              color: AppColors.sky,
                              title: 'Sound effects',
                              subtitle: 'Taps, escapes and rewards',
                              value: settings.soundEnabled,
                              onChanged: (v) {
                                _click();
                                ref.read(settingsProvider.notifier).setSoundEnabled(v);
                              },
                            ),
                            _rowDivider(),
                            _SwitchRow(
                              icon: Icons.music_note_rounded,
                              color: AppColors.violet,
                              title: 'Music',
                              subtitle: 'Relaxing background loop',
                              value: settings.musicEnabled,
                              onChanged: (v) {
                                _click();
                                ref.read(settingsProvider.notifier).setMusicEnabled(v);
                              },
                            ),
                            _rowDivider(),
                            _SwitchRow(
                              icon: Icons.vibration_rounded,
                              color: AppColors.mint,
                              title: 'Haptics',
                              subtitle: 'Gentle vibration on escapes',
                              value: settings.hapticsEnabled,
                              onChanged: (v) {
                                _click();
                                ref.read(settingsProvider.notifier).setHapticsEnabled(v);
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _SectionTitle('Board theme'),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 480 ? 3 : 2;
                          const spacing = 10.0;
                          final tileWidth = (constraints.maxWidth - spacing * (columns - 1)) / columns;
                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: [
                              for (final theme in GameThemes.all)
                                SizedBox(
                                  width: tileWidth,
                                  child: _ThemeTile(
                                    theme: theme,
                                    selected: settings.themeId == theme.id && (!theme.isPremium || premium),
                                    locked: theme.isPremium && !premium,
                                    onTap: () => _selectTheme(theme, premium),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      _SectionTitle('Premium visuals'),
                      GlassCard(
                        radius: 22,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        borderColor: premium ? AppColors.amber.withValues(alpha: 0.45) : null,
                        child: Column(
                          children: [
                            _SwitchRow(
                              icon: Icons.auto_awesome_rounded,
                              color: AppColors.amber,
                              title: 'Sparkle arrow effects',
                              subtitle: premium ? 'Glitter trails on escaping arrows' : 'Premium only — unlock sparkle trails',
                              value: premium && settings.premiumArrowEffects,
                              onChanged: premium
                                  ? (v) {
                                      _click();
                                      ref.read(settingsProvider.notifier).setPremiumArrowEffects(v);
                                    }
                                  : (_) => _lockedPremiumAction('Sparkle arrow effects are a Premium visual.'),
                            ),
                            _SwitchRow(
                              icon: Icons.auto_awesome_motion_rounded,
                              color: AppColors.gold,
                              title: 'Glossy arrows',
                              subtitle: premium ? 'Shiny highlights and soft glow' : 'Premium only — unlock glossy arrows',
                              value: premium && settings.premiumGlossyArrows,
                              onChanged: premium
                                  ? (v) {
                                      _click();
                                      ref.read(settingsProvider.notifier).setPremiumGlossyArrows(v);
                                    }
                                  : (_) => _lockedPremiumAction('Glossy arrows are a Premium visual.'),
                              trailing: !premium
                                  ? const Padding(
                                      padding: EdgeInsets.only(left: 6),
                                      child: Icon(Icons.lock_rounded, size: 16, color: AppColors.gold),
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      _SectionTitle('Account & privacy'),
                      GlassCard(
                        radius: 22,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        child: Column(
                          children: [
                            _ActionRow(
                              icon: Icons.restore_rounded,
                              color: AppColors.mint,
                              title: 'Restore purchases',
                              subtitle: premium
                                  ? 'Premium is active on this account'
                                  : 'Already subscribed? Bring Premium back',
                              trailing: restoring
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2.2),
                                    )
                                  : const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                              onTap: restoring ? null : _restore,
                            ),
                            if (_privacyOptionsRequired == true) ...[
                              _rowDivider(),
                              _ActionRow(
                                icon: Icons.privacy_tip_rounded,
                                color: AppColors.sky,
                                title: 'Ad privacy options',
                                subtitle: 'Change your consent for personalised ads',
                                trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                                onTap: _openPrivacyOptions,
                              ),
                            ],
                            _rowDivider(),
                            _ActionRow(
                              icon: Icons.policy_rounded,
                              color: AppColors.violet,
                              title: 'Privacy Policy',
                              subtitle: 'How the game handles your data',
                              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                              onTap: () {
                                _click();
                                unawaited(Navigator.of(context).pushNamed(AppRoutes.privacy));
                              },
                            ),
                            _rowDivider(),
                            _ActionRow(
                              icon: Icons.delete_forever_rounded,
                              color: AppColors.danger,
                              title: 'Reset progress',
                              subtitle: 'Erase local save data on this device',
                              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                              onTap: _resetProgress,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Column(
                          children: [
                            Text(
                              'Arrow Escape v${config.version} (${config.buildNumber})',
                              style: AppText.body(12.5, weight: 700, color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 4),
                            if (config.supportEmail.isNotEmpty)
                              Text(
                                'Support: ${config.supportEmail}',
                                style: AppText.body(12, color: AppColors.textMuted),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              '${RewardRules.freeHintsPerDay} free hints refill daily · Offline play supported',
                              textAlign: TextAlign.center,
                              style: AppText.body(12, color: AppColors.textMuted),
                            ),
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

  void _lockedPremiumAction(String message) {
    _click();
    unawaited(_showPremiumDialog(message));
  }

  Widget _rowDivider() => Container(
        height: 1,
        color: Colors.white.withValues(alpha: 0.07),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8, top: 4),
      child: Text(
        text.toUpperCase(),
        style: AppText.body(11.5, weight: 800, color: AppColors.textMuted).copyWith(letterSpacing: 1.2),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: AppText.display(14.5, weight: 600)),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(11.5, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          ?trailing,
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 19, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: AppText.display(14.5, weight: 600)),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(11.5, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({required this.theme, required this.selected, required this.locked, required this.onTap});

  final GameTheme theme;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${theme.name} theme${locked ? ', Premium locked' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: theme.backgroundGradient,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.amber : (locked ? AppColors.gold.withValues(alpha: 0.4) : Colors.white24),
              width: selected ? 2.4 : 1.2,
            ),
            boxShadow: selected
                ? [BoxShadow(color: AppColors.amber.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 4))]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      theme.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.display(15.5, weight: 700),
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle_rounded, size: 19, color: AppColors.amber)
                  else if (locked)
                    const Icon(Icons.lock_rounded, size: 16, color: AppColors.gold)
                  else if (theme.isPremium)
                    const Icon(Icons.workspace_premium_rounded, size: 16, color: AppColors.gold),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final color in theme.arrowColors.take(5))
                    Container(
                      width: 15,
                      height: 15,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                locked ? 'Premium theme' : theme.tagline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(11, weight: 700, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
