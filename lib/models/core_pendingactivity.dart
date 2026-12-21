import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/constants/constants_json.dart';

// for public "workouts"

// idea is to use full core activity to keep everything in case activity is made public as well
// but only one workout in one activity

class PendingActivity {
  String id = "";
  String uid = ""; // user id
  String notes = "";
  DateTime timestamp = DateTime.now();
  Activity activity = Activity("");

  PendingActivity(this.uid, this.notes, this.activity);

  PendingActivity.fromJsonFB(
      Map<String, dynamic> pendingActivity, String importID) {
    id = importID;
    uid = pendingActivity[jsonUID] ?? "";
    notes = pendingActivity[jsonNotes] ?? "";
    timestamp = parseDateTime(pendingActivity[jsonTimestamp], fallback: DateTime.now());
    activity = Activity.fromJsonFB(
        (pendingActivity[jsonActivity] as Map<dynamic, dynamic>?) ?? {});
    activity.pending = true;
  }

  Map<String, dynamic> toJsonFB() {
    activity.pending = true;
    return {
      jsonUID: uid,
      jsonNotes: notes,
      jsonTimestamp: timestamp,
      jsonActivity: activity.toJsonFB(saveAsPreset: true, updateTimeStamp: false),
    };
  }

  PendingActivity copyWith({
    String? id,
    String? uid,
    String? notes,
    DateTime? timestamp,
    Activity? activity,
  }) {
    Activity newActivity;
    if (activity != null) {
      newActivity = activity.copyWith();
    } else {
      newActivity = this.activity.copyWith();
    }

    PendingActivity newPendingActivity =
        PendingActivity(uid ?? this.uid, notes ?? this.notes, newActivity);

    newPendingActivity.id = id ?? this.id;
    newPendingActivity.timestamp = timestamp ?? this.timestamp;

    return newPendingActivity;
  }
}
