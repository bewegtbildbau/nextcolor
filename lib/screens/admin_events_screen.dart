import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_event.dart';
import 'package:nextcolor/providers/provider_events.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';

class AdminEventsScreen extends StatelessWidget {
  const AdminEventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<EventsProvider>(
      builder: (context, events, _) {
        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            title: const Text("Events"),
          ),
          body: events.events.isEmpty
              ? const Center(
                  child: Text("No events yet",
                      style: TextStyle(color: Colors.grey)))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: events.events.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, indent: 16, endIndent: 16),
                  itemBuilder: (context, index) {
                    final event = events.events[index];
                    return _EventTile(
                      event: event,
                      onDelete: () => events.deleteEventFB(event.id),
                    );
                  },
                ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => Navigator.pop(context),
            backgroundColor: Colors.white,
            child: const Icon(Icons.arrow_back),
          ),
        );
      },
    );
  }
}

class _EventTile extends StatelessWidget {
  final Event event;
  final VoidCallback onDelete;

  const _EventTile({required this.event, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (event.type) {
      jsonEventTypeDirectPublish => ("direct", Colors.blue),
      _ => (event.type, Colors.grey),
    };

    return ListTile(
      leading: Chip(
        label: Text(label,
            style: const TextStyle(fontSize: 11, color: Colors.white)),
        backgroundColor: color,
        padding: EdgeInsets.zero,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      title: Text(event.name, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${_itemTypeLabel(event.itemType)} · ${relativeTime(event.timestamp)}",
            style: const TextStyle(fontSize: 12),
          ),
          if (event.notes.isNotEmpty)
            Text(
              '"${event.notes}"',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline),
        tooltip: "Delete event",
        onPressed: onDelete,
      ),
      isThreeLine: event.notes.isNotEmpty,
    );
  }

  String _itemTypeLabel(String itemType) {
    return switch (itemType) {
      jsonNotificationRelatedTypeLocation => "Location",
      jsonNotificationRelatedTypeActivity => "Activity",
      _ => itemType,
    };
  }
}
