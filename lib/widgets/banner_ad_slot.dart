import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/providers.dart';

/// Bottom banner slot for menu screens. Hidden for premium players, during
/// bootstrap and whenever ads are unavailable (no consent, test environment).
class BannerAdSlot extends ConsumerWidget {
  const BannerAdSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final premium = ref.watch(premiumActiveProvider);
    if (premium) return const SizedBox.shrink();
    final ads = ref.watch(appServicesProvider).ads;
    return FutureBuilder<void>(
      future: ads.initialize(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done || !ads.canRequestAds) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 2),
          child: Center(child: ads.buildBanner()),
        );
      },
    );
  }
}
