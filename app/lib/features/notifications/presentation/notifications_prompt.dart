import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/molecules/info_sheet_content.dart';

/// Explains why Fairtrail wants to send notifications before Android asks.
/// Returns true only when the user taps "Turn on".
Future<bool> confirmTurnOnNotifications(BuildContext context) async {
  final turnOn = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => InfoSheetContent(
      icon: Icons.notifications_active_outlined,
      title: 'Turn on notifications?',
      lines: const [
        'Get a heads-up when the other parent logs an expense or responds to '
            'one.',
        'Notifications never show amounts.',
      ],
      primaryLabel: 'Turn on',
      onPrimary: () => Navigator.of(sheet).pop(true),
      secondaryLabel: 'Not now',
      onSecondary: () => Navigator.of(sheet).pop(false),
    ),
  );
  return turnOn ?? false;
}
