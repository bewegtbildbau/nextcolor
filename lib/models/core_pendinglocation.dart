import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/constants/constants_json.dart';

class PendingLocation {
  String id = "";
  String uid = ""; // user id
  String notes = "";
  DateTime timestamp = DateTime.now();
  Location location = Location("");

  PendingLocation(this.uid, this.notes, this.location);

  PendingLocation.fromJsonFB(
      Map<String, dynamic> pendingLocation, String importID) {
    id = importID;
    uid = pendingLocation[jsonUID] ?? "";
    notes = pendingLocation[jsonNotes] ?? "";
    timestamp = parseDateTime(pendingLocation[jsonTimestamp], fallback: DateTime.now());
    location = Location.fromJsonFB(
        (pendingLocation[jsonLocation] as Map<String, dynamic>?) ?? {jsonLocationName: ""});
    location.pending = true;
  }

  Map<String, dynamic> toJsonFB() {
    location.pending = true;
    return {
      jsonUID: uid,
      jsonNotes: notes,
      jsonTimestamp: timestamp,
      jsonLocation: location.toJsonFB(updateTimeStamp: false),
    };
  }

  PendingLocation copyWith({
    String? id,
    String? uid,
    String? notes,
    DateTime? timestamp,
    Location? location,
  }) {
    Location newLocation;
    if (location != null) {
      newLocation = location.copyWith();
    } else {
      newLocation = this.location.copyWith();
    }

    PendingLocation newPendingLocation =
        PendingLocation(uid ?? this.uid, notes ?? this.notes, newLocation);

    newPendingLocation.id = id ?? this.id;
    newPendingLocation.timestamp = timestamp ?? this.timestamp;

    return newPendingLocation;
  }
}
