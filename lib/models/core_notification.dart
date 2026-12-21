import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/constants/constants_json.dart';

class AppNotification {
  String id = "";
  String status = ""; // "approved" | "rejected"
  String message = "";
  String relatedId = "";
  String relatedType = ""; // "location" | "activity"
  String reason = "";
  bool read = false;
  DateTime timestamp = DateTime.now();

  AppNotification({
    required this.status,
    required this.message,
    this.relatedId = "",
    this.relatedType = "",
    this.reason = "",
  });

  AppNotification.fromJsonFB(Map<String, dynamic> data, String importID) {
    id = importID;
    status = data[jsonNotificationStatus] ?? "";
    message = data[jsonNotificationMessage] ?? "";
    relatedId = data[jsonNotificationRelatedId] ?? "";
    relatedType = data[jsonNotificationRelatedType] ?? "";
    reason = data[jsonNotificationReason] ?? "";
    read = data[jsonNotificationRead] ?? false;
    timestamp = parseDateTime(data[jsonTimestamp], fallback: DateTime.now());
  }

  Map<String, dynamic> toJsonFB() {
    return {
      jsonNotificationStatus: status,
      jsonNotificationMessage: message,
      jsonNotificationRelatedId: relatedId,
      jsonNotificationRelatedType: relatedType,
      jsonNotificationReason: reason,
      jsonNotificationRead: read,
      jsonTimestamp: timestamp,
    };
  }
}
