import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_notification.dart';
import 'package:nextcolor/providers/provider_notifications.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationsProvider>(
      builder: (context, notifications, _) {
        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            title: const Text("Notifications"),
            actions: [
              if (notifications.unreadCount > 0)
                TextButton(
                  onPressed: notifications.markAllRead,
                  child: const Text("Mark all read"),
                ),
            ],
          ),
          body: notifications.notifications.isEmpty
              ? const Center(child: Text("No notifications yet"))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: notifications.notifications.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, indent: 16, endIndent: 16),
                  itemBuilder: (context, index) {
                    final n = notifications.notifications[index];
                    return _NotificationTile(
                      notification: n,
                      onTap: () {
                        if (!n.read) notifications.markRead(n.id);
                      },
                    );
                  },
                ),
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const _NotificationTile({required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (notification.status) {
      jsonNotificationStatusApproved => (
          Icons.check_circle_outline,
          Colors.green
        ),
      jsonNotificationStatusRejected => (
          Icons.cancel_outlined,
          colorScheme.error
        ),
      _ => (Icons.hourglass_empty_rounded, colorScheme.onSurfaceVariant),
    };

    return ListTile(
      onTap: onTap,
      tileColor: notification.read
          ? null
          : colorScheme.primaryContainer.withValues(alpha: 0.15),
      leading: Icon(icon, color: color),
      title: Text(
        notification.message,
        style: TextStyle(
          fontWeight: notification.read ? FontWeight.normal : FontWeight.bold,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (notification.reason.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                notification.reason,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ),
          Text(
            relativeTime(notification.timestamp),
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      isThreeLine: notification.reason.isNotEmpty,
    );
  }
}
