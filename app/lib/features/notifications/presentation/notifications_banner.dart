import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/tokens/app_tokens.dart';
import '../application/notifications_controller.dart';
import 'notifications_prompt.dart';

/// Offers push notifications. The permission prompt appears only after the
/// user taps Enable. Hidden when push is unavailable, on, or refused.
class NotificationsBanner extends ConsumerStatefulWidget {
  const NotificationsBanner({super.key});

  @override
  ConsumerState<NotificationsBanner> createState() =>
      _NotificationsBannerState();
}

class _NotificationsBannerState extends ConsumerState<NotificationsBanner> {
  bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(notificationsControllerProvider);
    if (_dismissed || status != NotificationsStatus.off) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Get a heads-up when the other parent logs an expense or '
                'responds to one. Notifications never show amounts.',
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => setState(() => _dismissed = true),
                    child: const Text('Not now'),
                  ),
                  FilledButton(
                    onPressed: _enable,
                    child: const Text('Enable notifications'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _enable() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await confirmTurnOnNotifications(context)) return;
    final ok = await ref
        .read(notificationsControllerProvider.notifier)
        .enable();
    if (!ok && mounted) {
      final denied =
          ref.read(notificationsControllerProvider) ==
          NotificationsStatus.denied;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            denied
                ? 'Notifications are off. You can allow them in system settings.'
                : 'Could not turn on notifications. Try again.',
          ),
        ),
      );
    }
  }
}
