import 'package:material_ui/material_ui.dart';

import '../molecules/event_trail_tile.dart';

/// Plain data for one trail entry.
class EventTrailItem {
  const EventTrailItem({
    required this.title,
    required this.actor,
    required this.timestamp,
    this.details = const [],
  });

  final String title;
  final String actor;
  final String timestamp;
  final List<String> details;
}

/// The full, oldest-first history of an expense.
class EventTrail extends StatelessWidget {
  const EventTrail({super.key, required this.items});

  final List<EventTrailItem> items;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < items.length; i++)
        EventTrailTile(
          title: items[i].title,
          actor: items[i].actor,
          timestamp: items[i].timestamp,
          details: items[i].details,
          isLast: i == items.length - 1,
        ),
    ],
  );
}
