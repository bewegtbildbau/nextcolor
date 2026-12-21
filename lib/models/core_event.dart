import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/constants/constants_json.dart';

class Event {
  String id = "";
  String type = ""; // e.g. jsonEventTypeDirectPublish
  String uid = ""; // submitter
  String itemId = "";
  String itemType = ""; // jsonNotificationRelatedTypeLocation / Activity
  String name = "";
  String notes = "";
  DateTime timestamp = DateTime.now();

  Event({
    required this.type,
    required this.uid,
    required this.itemId,
    required this.itemType,
    required this.name,
    this.notes = "",
  });

  Event.fromJsonFB(Map<String, dynamic> data, String importID) {
    id = importID;
    type = data[jsonEventType] ?? "";
    uid = data[jsonUID] ?? "";
    itemId = data[jsonEventItemId] ?? "";
    itemType = data[jsonEventItemType] ?? "";
    name = data[jsonEventName] ?? "";
    notes = data[jsonNotes] ?? "";
    timestamp = parseDateTime(data[jsonTimestamp], fallback: DateTime.now());
  }

  Map<String, dynamic> toJsonFB() {
    return {
      jsonEventType: type,
      jsonUID: uid,
      jsonEventItemId: itemId,
      jsonEventItemType: itemType,
      jsonEventName: name,
      jsonNotes: notes,
      jsonTimestamp: timestamp,
    };
  }
}
