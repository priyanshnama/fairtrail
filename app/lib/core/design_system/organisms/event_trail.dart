import 'package:material_ui/material_ui.dart';

import '../molecules/timeline_tile.dart';

/// Plain data for one trail entry.
class EventTrailItem {
  const EventTrailItem({
    required this.title,
    required this.actor,
    required this.timestamp,
    this.details = const [],
    this.note,
    this.alert = false,
  });

  final String title;
  final String actor;
  final String timestamp;
  final List<String> details;

  /// Quoted text box under the entry (e.g. a dispute reason).
  final String? note;
  final bool alert;
}

/// The full, oldest-first history of an expense.
class EventTrail extends StatelessWidget {
  const EventTrail({super.key, required this.items});

  final List<EventTrailItem> items;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < items.length; i++)
        TimelineTile(
          title: items[i].title,
          meta: '${items[i].actor} · ${items[i].timestamp}',
          details: items[i].details,
          note: items[i].note,
          alert: items[i].alert,
          isLast: i == items.length - 1,
        ),
    ],
  );
}
