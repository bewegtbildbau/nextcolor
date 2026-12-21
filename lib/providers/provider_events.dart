import 'dart:async';

import 'package:nextcolor/data/doc_store.dart';
import 'package:flutter/material.dart';
import 'package:logger/logger.dart';
import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_event.dart';
import 'package:nextcolor/providers/provider_appuser.dart';

var logger = Logger();

class EventsProvider extends ChangeNotifier {
  final List<Event> _events = [];
  StreamSubscription? _eventsSubscription;

  EventsProvider();

  List<Event> get events => List.unmodifiable(_events);

  static DocCollection get _collection => backend.collection(firebaseEvents);

  void listenToEvents() {
    _eventsSubscription?.cancel();

    _eventsSubscription = _collection
        .watch(orderBy: jsonTimestamp, descending: true, limit: 100)
        .listen((changes) {
      for (var change in changes) {
        try {
          final event = Event.fromJsonFB(change.doc.data, change.doc.id);
          switch (change.type) {
            case DocChangeType.added:
            case DocChangeType.modified:
              final index = _events.indexWhere((e) => e.id == change.doc.id);
              if (index != -1) {
                _events[index] = event;
              } else {
                _events.add(event);
              }
              break;
            case DocChangeType.removed:
              _events.removeWhere((e) => e.id == change.doc.id);
              break;
          }
        } catch (e) {
          logger.e("Failed to parse event ${change.doc.id}: $e");
        }
      }
      _events.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      notifyListeners();
    }, onError: (error) {
      logger.e("Events stream error: $error");
    });
  }

  Future<void> deleteEventFB(String id) async {
    try {
      await _collection.delete(id);
    } catch (e) {
      logger.e("Failed to delete event $id: $e");
    }
  }

  /// Records an admin event. Call this from anywhere after a direct publish or
  /// other admin-relevant action. Fire-and-forget — errors are logged, not thrown.
  static Future<void> recordFB({
    required String type,
    required String uid,
    required String itemId,
    required String itemType,
    required String name,
    String notes = "",
  }) async {
    try {
      final event = Event(
        type: type,
        uid: uid,
        itemId: itemId,
        itemType: itemType,
        name: name,
        notes: notes,
      );
      await _collection.add(event.toJsonFB());
    } catch (e) {
      logger.e("Failed to record event: $e");
    }
  }

  Future<void> updateUser(AppUser appUser) async {
    if (appUser.loggedIn && appUser.isAdmin()) {
      listenToEvents();
    } else if (!appUser.loggedIn) {
      _eventsSubscription?.cancel();
      _events.clear();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _eventsSubscription?.cancel();
    super.dispose();
  }
}
