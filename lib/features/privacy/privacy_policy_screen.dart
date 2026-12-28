import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../features/rewards/reward_rules.dart';
import '../../state/providers.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/themed_background.dart';

/// In-app privacy policy covering local save data, AdMob/UMP and Google Play
/// Billing. Contact details and URLs come from [AppConfig].
class PrivacyPolicyScreen extends ConsumerWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppConfig config = ref.watch(appServicesProvider).config;
    final sections = _sections(config);

    return ThemedScaffold(
      body: Column(
        children: [
          const ScreenHeader(title: 'Privacy Policy', subtitle: 'Last updated: 1 January 2026'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GlassCard(
                        radius: 20,
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        borderColor: AppColors.mint.withValues(alpha: 0.4),
                        shadow: false,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.shield_rounded, color: AppColors.mint, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Arrow Escape is an offline puzzle game. Your progress stays on your device, and we do not run accounts or collect personal profiles.',
                                style: AppText.body(13, color: AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final section in sections)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GlassCard(
                            radius: 20,
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                            shadow: false,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(section.title, style: AppText.display(16, weight: 700)),
                                const SizedBox(height: 6),
                                for (final paragraph in section.paragraphs)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(
                                      paragraph,
                                      style: AppText.body(13, color: AppColors.textSecondary, height: 1.45),
                                    ),
                                  ),
                                if (section.bullets.isNotEmpty)
                                  for (final bullet in section.bullets)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.only(top: 6, right: 8),
                                            child: Container(
                                              width: 5,
                                              height: 5,
                                              decoration: const BoxDecoration(
                                                color: AppColors.amber,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              bullet,
                                              style: AppText.body(12.5, color: AppColors.textSecondary, height: 1.4),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      Center(
                        child: Text(
                          'Arrow Escape v${config.version} (${config.buildNumber})',
                          style: AppText.body(12, weight: 700, color: AppColors.textMuted),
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

  static List<_Section> _sections(AppConfig config) => [
        const _Section(
          title: '1. Who we are',
          paragraphs: [
            'Arrow Escape ("the game", "we", "us") is a casual puzzle game distributed on Google Play. This policy explains what information is processed when you install and play the game, why it is processed and the choices you have.',
          ],
        ),
        _Section(
          title: '2. Information stored on your device',
          paragraphs: [
            'The game keeps a local save file using on-device storage (Hive and Android SharedPreferences). This includes:',
          ],
          bullets: const [
            'Campaign progress: completed levels, stars, best moves and times.',
            'Wallet and rewards: coins, hints, daily login cycle, daily challenge results and streaks.',
            'Statistics and achievements, including which achievement rewards you have claimed.',
            'Settings: sound, music, haptics, selected theme and premium visual toggles.',
            'A cached copy of your premium entitlement, used only as an offline grace period and refreshed with Google Play whenever the store is reachable.',
          ],
        ),
        const _Section(
          title: '3. Advertising',
          paragraphs: [
            'The free version of the game shows ads supplied by Google AdMob: a banner on menu screens, occasional interstitials between completed levels (frequency-capped) and optional rewarded videos that you choose to watch in exchange for coins, hints or extra moves. There are no ads during gameplay and no ads for Premium members.',
            'Google Mobile Ads may process device identifiers (such as the Android advertising ID), IP address, approximate location derived from IP, ad interaction data and diagnostic information to deliver and measure ads and to prevent fraud. Where required by law (for example in the EEA, the UK and Switzerland), a Google-certified consent form (User Messaging Platform) asks for your choices before any personalised advertising or storage is used. You can change or withdraw your consent at any time from Settings → Ad privacy options when this option is available in your region.',
            'For more information, see Google\'s Privacy Policy at https://policies.google.com/privacy and Google\'s Advertising policies at https://policies.google.com/technologies/ads.',
          ],
        ),
        const _Section(
          title: '4. Purchases and subscriptions',
          paragraphs: [
            'Premium plans (monthly, yearly and lifetime) are sold and processed entirely by Google Play Billing. We never receive or store your payment card details. The game receives the product identifier, purchase token, purchase time and subscription expiry status so it can verify and restore your entitlement.',
            'Purchase receipts are validated locally against Google Play purchase data. If the app is built with an optional verification server (VERIFY_URL), the purchase token and product identifier are sent to that server only to confirm validity; they are not used for advertising or profiling. You can manage or cancel subscriptions in Google Play → Payments & subscriptions → Subscriptions. Refund requests are handled by Google Play according to its policies.',
          ],
        ),
        const _Section(
          title: '5. Data we do not collect',
          paragraphs: [
            'The game has no user accounts, no social features, no analytics SDK of our own and no third-party trackers beyond Google Mobile Ads and Google Play Billing. We do not collect your name, email address, contacts, precise location, photos, files or microphone data.',
          ],
        ),
        const _Section(
          title: '6. How information is used and shared',
          paragraphs: [
            'On-device data is used only to run the game: saving progress, applying rewards, honouring your settings and unlocking purchased content. It is not sold or rented.',
            'Data processed by Google Mobile Ads and Google Play Billing is shared with Google as described in sections 3 and 4, under Google\'s own privacy terms. We do not share data with any other third party unless required by law.',
          ],
        ),
        _Section(
          title: '7. Retention and deleting your data',
          paragraphs: [
            'Local save data stays on your device until you delete it. You can erase all local progress at any time from Settings → Reset progress. Uninstalling the game removes the local save file. Purchases remain associated with your Google account and can be restored after reinstalling.',
            'Consent choices are stored by the Google UMP SDK on your device and can be changed from Settings → Ad privacy options while that option is offered in your region. To exercise rights regarding data held by Google, please use Google\'s privacy tools or contact us.',
          ],
        ),
        const _Section(
          title: '8. Children\'s privacy',
          paragraphs: [
            'The game is not specifically directed to children under 13 (or the equivalent minimum age in your country). We do not knowingly collect personal information from children. If you believe a child has provided information through the advertising or billing services, please contact us so we can help address it.',
          ],
        ),
        _Section(
          title: '9. Your rights',
          paragraphs: [
            'Depending on where you live (for example under the GDPR or CCPA/CPRA), you may have rights to access, correct, delete, restrict or object to processing of personal data, and to withdraw consent. Because the game stores gameplay data only on your device, you control it directly with Reset progress and by adjusting ad consent options. For requests relating to Google\'s processing, contact us using the details below and we will direct you to the appropriate Google tool.',
          ],
        ),
        _Section(
          title: '10. Security and international transfers',
          paragraphs: [
            'We use reasonable technical measures to protect local data, and purchases are verified through Google Play\'s secured services. No method of storage or transmission is completely secure. Google may process data in countries other than yours under the safeguards described in Google\'s privacy policy.',
          ],
        ),
        _Section(
          title: '11. Changes to this policy',
          paragraphs: [
            'We may update this policy as the game evolves or legal requirements change. Material changes will be reflected by the "Last updated" date at the top of this screen and, where appropriate, by an in-app notice before the change takes effect.',
          ],
        ),
        _Section(
          title: '12. Contact us',
          paragraphs: [
            if (config.supportEmail.isNotEmpty) 'Questions about this policy or your data? Email ${config.supportEmail}.',
            if (config.privacyPolicyUrl.isNotEmpty) 'Online version: ${config.privacyPolicyUrl}',
            if (config.termsUrl.isNotEmpty) 'Terms of service: ${config.termsUrl}',
            'Free hints: ${RewardRules.freeHintsPerDay} refill daily. We aim to respond to privacy requests within 30 days.',
          ],
        ),
      ];
}

class _Section {
  const _Section({required this.title, required this.paragraphs, this.bullets = const []});
  final String title;
  final List<String> paragraphs;
  final List<String> bullets;
}
