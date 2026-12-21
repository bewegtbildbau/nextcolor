import 'dart:async';

import 'package:nextcolor/data/doc_store.dart';
import 'package:flutter/material.dart';
import 'package:logger/logger.dart';
import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_notification.dart';
import 'package:nextcolor/providers/provider_appuser.dart';

var logger = Logger();

class NotificationsProvider extends ChangeNotifier {
  AppUser user = AppUser();
  final List<AppNotification> _notifications = [];
  StreamSubscription? _notificationsSubscription;

  NotificationsProvider();

  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  int get unreadCount => _notifications.where((n) => !n.read).length;

  static DocCollection _collection(String uid) =>
      backend.collection("$firebaseUsers/$uid/$firebaseNotifications");

  void listenToNotifications() {
    _notificationsSubscription?.cancel();

    _notificationsSubscription = _collection(user.uid)
        .watch(orderBy: jsonTimestamp, descending: true, limit: 50)
        .listen((changes) {
      for (var change in changes) {
        try {
          final notification =
              AppNotification.fromJsonFB(change.doc.data, change.doc.id);
          switch (change.type) {
            case DocChangeType.added:
            case DocChangeType.modified:
              final index =
                  _notifications.indexWhere((n) => n.id == change.doc.id);
              if (index != -1) {
                _notifications[index] = notification;
              } else {
                _notifications.add(notification);
              }
              break;
            case DocChangeType.removed:
              _notifications.removeWhere((n) => n.id == change.doc.id);
              break;
          }
        } catch (e) {
          logger.e("Failed to parse notification ${change.doc.id}: $e");
        }
      }
      _notifications.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      notifyListeners();
    }, onError: (error) {
      logger.e("Notifications stream error: $error");
    });
  }

  Future<void> markRead(String id) async {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index == -1) return;
    _notifications[index].read = true;
    notifyListeners();
    try {
      await _collection(user.uid).update(id, {jsonNotificationRead: true});
    } catch (e) {
      logger.e("Failed to mark notification as read: $e");
    }
  }

  Future<void> markAllRead() async {
    final unread = _notifications.where((n) => !n.read).toList();
    if (unread.isEmpty) return;
    for (var n in unread) {
      n.read = true;
    }
    notifyListeners();
    try {
      await Future.wait(unread.map((n) =>
          _collection(user.uid).update(n.id, {jsonNotificationRead: true})));
    } catch (e) {
      logger.e("Failed to mark all as read: $e");
    }
  }

  /// Called by admin screens to send a notification to any user.
  static Future<void> sendNotification({
    required String uid,
    required String type,
    required String message,
    String relatedId = "",
    String relatedType = "",
    String reason = "",
  }) async {
    try {
      final notification = AppNotification(
        status: type,
        message: message,
        relatedId: relatedId,
        relatedType: relatedType,
        reason: reason,
      );
      await _collection(uid).add(notification.toJsonFB());
    } catch (e) {
      logger.e("Failed to send notification to $uid: $e");
    }
  }

  Future<void> updateUser(AppUser appUser) async {
    if (appUser.loggedIn && appUser.uid.isNotEmpty && appUser.uid != user.uid) {
      user = appUser;
      _notifications.clear();
      listenToNotifications();
    } else if (!appUser.loggedIn) {
      _notificationsSubscription?.cancel();
      _notifications.clear();
      user = AppUser();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _notificationsSubscription?.cancel();
    super.dispose();
  }
}
