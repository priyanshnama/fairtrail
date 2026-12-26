import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/crash/crash_reporter.dart';
import 'core/design_system/tokens/app_theme.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/routing/app_router.dart';
import 'features/billing/application/billing_controller.dart';
import 'features/billing/data/play_billing_store.dart';
import 'features/recurring/application/recurring_providers.dart';
import 'features/recurring/data/reminder_scheduler.dart';
import 'features/guide/application/guide_providers.dart';
import 'features/guide/data/seen_flags_store.dart';
import 'features/notifications/application/notifications_controller.dart';
import 'features/notifications/data/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Crash reporting goes first so that a failure later in start-up is
  // reported. Without google-services.json the reporter does nothing.
  final crashReporter = await startCrashReporter(
    firebaseAvailable: await initializeFirebaseOnce(),
    collectionEnabled: !kDebugMode,
  );
  installCrashHandlers(crashReporter);
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseKey,
  );
  final prefs = await SharedPreferences.getInstance();
  final PushService push = AppConfig.pushEnabled
      ? await FcmPushService.tryCreate()
      : const NoopPushService();
  runApp(
    ProviderScope(
      overrides: [
        seenFlagsStoreProvider.overrideWithValue(
          SharedPrefsSeenFlagsStore(prefs),
        ),
        billingStoreProvider.overrideWithValue(PlayBillingStore()),
        reminderSchedulerProvider.overrideWithValue(
          LocalNotificationsReminderScheduler(),
        ),
        pushServiceProvider.overrideWithValue(push),
      ],
      child: const FairtrailApp(),
    ),
  );
}

class FairtrailApp extends ConsumerWidget {
  const FairtrailApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(notificationOpenerProvider);
    return MaterialApp.router(
      title: 'Fairtrail',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      routerConfig: ref.watch(routerProvider),
      // A corner ribbon on every screen of a build that talks to the dev
      // backend, so test data is never mistaken for the real thing.
      builder: (context, child) => AppConfig.isProd
          ? child!
          : Banner(
              message: 'DEV',
              location: BannerLocation.topStart,
              child: child!,
            ),
    );
  }
}
