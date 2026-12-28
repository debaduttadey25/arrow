import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/navigation/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'state/providers.dart';

/// Root widget: theme, navigation and app lifecycle glue.
class ArrowEscapeApp extends ConsumerStatefulWidget {
  const ArrowEscapeApp({super.key});

  @override
  ConsumerState<ArrowEscapeApp> createState() => _ArrowEscapeAppState();
}

class _ArrowEscapeAppState extends ConsumerState<ArrowEscapeApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final services = ref.read(appServicesProvider);
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        unawaited(services.audio.handleAppBackgrounded());
      case AppLifecycleState.resumed:
        unawaited(services.audio.handleAppResumed());
        // A new calendar day may have started while the app was in the
        // background: refill free hints and rebuild today's daily challenge.
        ref.invalidate(dailyChallengeProvider);
        ref.read(progressProvider.notifier).syncDailyState();
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Arrow Escape',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      initialRoute: AppRoutes.splash,
      onGenerateRoute: onGenerateAppRoute,
      builder: (context, child) {
        // Keep system text scaling in a range the layouts are designed for.
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.25),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
