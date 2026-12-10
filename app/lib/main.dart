import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/design_system/tokens/app_theme.dart';
import 'core/routing/app_router.dart';
import 'features/billing/application/billing_controller.dart';
import 'features/billing/application/play_billing_export_access.dart';
import 'features/billing/data/play_billing_store.dart';
import 'features/export/application/export_access.dart';
import 'features/recurring/application/recurring_providers.dart';
import 'features/recurring/data/reminder_scheduler.dart';
import 'features/settings/application/theme_mode_controller.dart';
import 'features/settings/data/theme_mode_store.dart';
import 'features/notifications/application/notifications_controller.dart';
import 'features/notifications/data/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseKey,
  );
  final prefs = await SharedPreferences.getInstance();
  final push = await FcmPushService.tryCreate();
  runApp(
    ProviderScope(
      overrides: [
        themeModeStoreProvider.overrideWithValue(
          SharedPreferencesThemeModeStore(prefs),
        ),
        billingStoreProvider.overrideWithValue(PlayBillingStore()),
        reminderSchedulerProvider.overrideWithValue(
          LocalNotificationsReminderScheduler(),
        ),
        pushServiceProvider.overrideWithValue(push),
        exportAccessProvider.overrideWith(playBillingExportAccessFactory),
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
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
