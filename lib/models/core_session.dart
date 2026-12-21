import 'package:nextcolor/data/doc_store.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/models/core_board.dart';

import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_mapposition.dart';
import 'package:nextcolor/models/core_workout.dart';

import '../constants/constants_json.dart';

import 'dart:developer';

class Session {
  String id =
      ""; // through firebase ... is unique identifier (in contrast to activity (name) or location (name, country, city)
  DateTime date = DateTime.now();

  double? exertionLevel; // 1-10 scale
  double? duration;
  String notes = "";
  Location location = Location("");
  List<Activity> activities = <Activity>[];
  MapPosition currentPosition = MapPosition(0, 0);
  DateTime lastModified = DateTime.fromMillisecondsSinceEpoch(0);
  bool editMode = true;

  // only needed when interacting ... not in copyWith or from/to
  String selectedStyle = "";
  String selectedGradingSystem = "";
  Activity focusActivity = Activity("");
  Workout focusWorkout = Workout("");
  Board focusBoard = Board("");

  Map notIngested = {};

  Session();

  Session.fromJsonFB(Map<String, dynamic> session, {String importID = ""}) {
    try {
      if (session.containsKey(jsonLastModifiedFB)) {
        if (session[jsonLastModifiedFB] != null) {
          lastModified = parseDateTime(session[jsonLastModifiedFB]);
          session.remove(jsonLastModifiedFB);
        } else {
          log("no timestamp for $id");
          log(session.toString());
        }
      }

      if (session.containsKey(jsonID)) {
        id = session[jsonID];
      }

      if (importID.isNotEmpty) {
        id = importID;
      }

      location = Location.fromJsonFB(session[jsonLocation]);
      if (location.notIngested.isNotEmpty) {
        notIngested[jsonLocation] = location.notIngested;
      }
      session.remove(jsonLocation);
      // Older FIT imports were saved in UTC; all other dates are local.
      date = DateTime.parse(session[jsonSessionDate]).toLocal();
      session.remove(jsonSessionDate);
      exertionLevel = session[jsonSessionExertionLevel]?.toDouble();
      session.remove(jsonSessionExertionLevel);
      duration = session[jsonSessionDuration]?.toDouble();
      session.remove(jsonSessionDuration);
      notes = session[jsonSessionNotes] ?? "";
      if (session.containsKey(jsonActivities)) {
        for (var activity in (session[jsonActivities] as List<dynamic>)) {
          activities.add(Activity.fromJsonFB(activity));
          if (activities.last.notIngested.isNotEmpty) {
            if (!notIngested.containsKey(jsonActivities)) {
              notIngested[jsonActivities] = [{}];
            }
            (notIngested[jsonActivities] as List<Map>)
                .add(activities.last.notIngested);
          }
        }
        session.remove(jsonActivities);
      }
      notIngested.addAll(session);
    } catch (e) {
      log("Error on FB session ingestion");
      log(e.toString());
      log(id);
      log(session.toString());
    }
  }

  Map<String, dynamic> toJsonFB({required bool updateTimeStamp}) {
    List<Map> activitiesMap = [];
    for (var activity in activities) {
      if (activity.isSelected) {
        activitiesMap.add(activity.toJsonFB(updateTimeStamp: false));
      }
    }
    Map locationMap = location.toJsonFB(updateTimeStamp: false);
    locationMap.remove(jsonLastModifiedFB);

    return {
      jsonSessionDate: date.toString(),
      jsonLocation: locationMap,
      if (exertionLevel != null) jsonSessionExertionLevel: exertionLevel,
      if (duration != null) jsonSessionDuration: duration,
      jsonSessionNotes: notes,
      jsonActivities: activitiesMap,
      jsonLastModifiedFB:
          updateTimeStamp ? DateTime.now() : lastModified
      // lastModifiedFunction ? FieldValue.serverTimestamp() : lastModified
    };
  }

  Map<String, dynamic> toDraftJson() {
    final List<Map> activitiesMap =
        activities.map((a) => a.toDraftJson()).toList();
    Map locationMap = location.toJsonFB(updateTimeStamp: false);
    locationMap.remove(jsonLastModifiedFB);

    return {
      jsonSessionDate: date.toString(),
      jsonLocation: locationMap,
      if (exertionLevel != null) jsonSessionExertionLevel: exertionLevel,
      if (duration != null) jsonSessionDuration: duration,
      jsonSessionNotes: notes,
      jsonActivities: activitiesMap,
      jsonDraftFocusActivity: focusActivity.name,
      jsonDraftFocusWorkout: focusWorkout.name,
      jsonDraftFocusBoard: focusBoard.name,
    };
  }

  Session.fromDraftJson(Map<String, dynamic> session) {
    try {
      location = Location.fromJsonFB(session[jsonLocation]);
      session.remove(jsonLocation);
      date = DateTime.parse(session[jsonSessionDate]).toLocal();
      session.remove(jsonSessionDate);
      exertionLevel = session[jsonSessionExertionLevel]?.toDouble();
      session.remove(jsonSessionExertionLevel);
      duration = session[jsonSessionDuration]?.toDouble();
      session.remove(jsonSessionDuration);
      notes = session[jsonSessionNotes] ?? "";
      session.remove(jsonSessionNotes);

      if (session.containsKey(jsonActivities)) {
        for (var activity in (session[jsonActivities] as List<dynamic>)) {
          activities.add(Activity.fromDraftJson(activity));
        }
        session.remove(jsonActivities);
      }

      final focusActivityName =
          session[jsonDraftFocusActivity] as String? ?? "";
      final focusWorkoutName = session[jsonDraftFocusWorkout] as String? ?? "";
      final focusBoardName = session[jsonDraftFocusBoard] as String? ?? "";

      if (focusActivityName.isNotEmpty) {
        focusActivity = getActivity(focusActivityName);
      }
      if (focusWorkoutName.isNotEmpty && focusActivity.name.isNotEmpty) {
        focusWorkout = focusActivity.getWorkout(focusWorkoutName, false);
      }
      if (focusBoardName.isNotEmpty) {
        focusBoard = getActivity(jsonActivityTypeTrainingBoard)
            .getBoard(focusBoardName, false);
      }
    } catch (e) {
      log("Error on draft session ingestion: $e");
    }
  }

  Session copyWith({
    String? id,
    DateTime? date,
    double? exertionLevel,
    double? duration,
    String? notes,
    Location? location,
    List<Activity>? activities,
    Activity? focusActivity,
    Workout? focusWorkout,
    MapPosition? currentPosition,
    DateTime? lastModified,
    bool? editMode,
  }) {
    Session newSession = Session();

    newSession.id = id ?? this.id;
    newSession.date = date ?? this.date;
    newSession.exertionLevel = exertionLevel ?? this.exertionLevel;
    newSession.duration = duration ?? this.duration;
    newSession.notes = notes ?? this.notes;
    newSession.lastModified = lastModified ?? this.lastModified;
    newSession.editMode = editMode ?? this.editMode;

    newSession.focusWorkout = focusWorkout ?? this.focusWorkout;
    newSession.focusActivity = focusActivity ?? this.focusActivity;

    if (location != null) {
      newSession.location = location.copyWith();
    } else {
      newSession.location = this.location.copyWith();
    }

    if (currentPosition != null) {
      newSession.currentPosition = currentPosition.copyWith();
    } else {
      newSession.currentPosition = this.currentPosition.copyWith();
    }

    if (activities != null) {
      newSession.activities =
          activities.map((activity) => activity.copyWith()).toList();
    } else {
      newSession.activities =
          this.activities.map((activity) => activity.copyWith()).toList();
    }

    return newSession;
  }

  void setTime(TimeOfDay time) {
    date = DateTime(date.year, date.month, date.day, time.hour, time.minute,
        date.second, date.millisecond, date.microsecond);
  }

  void setDate(DateTime dateTime) {
    date = DateTime(dateTime.year, dateTime.month, dateTime.day, date.hour,
        date.minute, date.second, date.millisecond, date.microsecond);
  }

  void setDuration(TimeOfDay result) {
    duration = result.hour + result.minute / 60;
  }

  List<String> getActivityNames() {
    return activities.map((activity) => activity.name).toList();
  }

  Activity getActivity(String name) {
    if (activities.where((activity) => activity.name == name).length > 1) {
      log('Session $id has multiple activities named $name');
    }
    if (activities.any((activity) => activity.name == name)) {
      return activities.firstWhere((activity) => activity.name == name);
    } else {
      return Activity("");
    }
  }

  removeActivity(String name) {
    activities.removeWhere((activity) => activity.name == name);
  }

  bool activityIsDuplicate(Activity newActivity) {
    return (activities.any((activity) => activity.name == newActivity.name));
  }

  addActivity(Activity newActivity) {
    // adds an activity but checks if activity (and workouts) exist
    if (activityIsDuplicate(newActivity)) {
      for (var workout in newActivity.workouts) {
        getActivity(newActivity.name).addWorkout(workout);
      }
      for (var board in newActivity.boards) {
        getActivity(newActivity.name).addBoard(board);
      }
      for (var field in newActivity.fields) {
        getActivity(newActivity.name).addField(field);
      }
    } else {
      activities.add(newActivity);
    }
  }

  void addActivities(List<Activity> activities) {
    for (Activity activity in activities) {
      addActivity(activity);
    }
  }

  Session toUser() {
    return copyWith(
        location: location.toUser(),
        activities: activities.map((activity) => activity.toUser()).toList());
  }
}
