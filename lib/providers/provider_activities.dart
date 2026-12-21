//loading, editing, saving of data presets for locations, activities, ...

import 'dart:async';
import 'dart:convert';

import 'package:nextcolor/data/doc_store.dart';
import 'package:flutter/material.dart';
import 'package:diacritic/diacritic.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_pendingactivity.dart';
import 'package:nextcolor/models/core_workout.dart';
import 'package:nextcolor/models/core_activity.dart';

import 'package:logger/logger.dart';
import 'package:nextcolor/providers/provider_appuser.dart' hide logger;
import 'package:nextcolor/providers/provider_events.dart' hide logger;
import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/constants/constants_json.dart';

import '../utils/file_helper.dart';

var logger = Logger();

class ActivityPresets extends ChangeNotifier {
  AppUser user = AppUser();
  bool dataLoading = false;

  late DocCollection userActivitiesCollection;
  DocCollection publicActivitiesCollection =
      backend.collection(firebasePublicActivities);
  DocCollection pendingActivitiesCollection =
      backend.collection(firebasePendingActivities);

  List<Activity> _userActivities = [];
  List<Activity> _publicActivities = [];
  final List<PendingActivity> _pendingActivities = [];

  List<FlaggedActivity> _flaggedActivities = [];

  StreamSubscription? _userActivitiesSubscription;
  StreamSubscription? _publicActivitiesSubscription;
  StreamSubscription? _pendingActivitiesSubscription;

  ActivityPresets();

  // "private"

  List<Activity> _activities(bool public) {
    if (public) {
      return _publicActivities;
    } else {
      return _userActivities;
    }
  }

  void _sortActivities(List<Activity> activities) {
    activities.sort((a, b) => removeDiacritics(a.name.toLowerCase())
        .compareTo(removeDiacritics(b.name.toLowerCase())));
  }

  Future<List<Activity>> _getActivitiesCollectionFB(
      {required bool public, bool cacheOnly = false}) async {
    DateTime lastModifiedLocal = DateTime.fromMillisecondsSinceEpoch(0);

    List<Activity> activitiesFB = [];

    DocCollection collection;

    if (public) {
      collection = publicActivitiesCollection;
    } else {
      collection = userActivitiesCollection;
    }

    logger.d("activities loading from cache START");

    var cacheActivities = await collection.getAll(
        orderBy: jsonLastModifiedFB,
        descending: true,
        source: ReadSource.cache);

    logger.d("activities loading from cache DONE");

    List<Activity> cachedActivities = [];

    for (var doc in cacheActivities) {
      cachedActivities.add(Activity.fromJsonFB(doc.data, importID: doc.id));
    }
    activitiesFB = cachedActivities;

    logger.d("${activitiesFB.length} activities added from cache");

    if (!cacheOnly) {
      if (activitiesFB.isNotEmpty) {
        lastModifiedLocal = activitiesFB.first.lastModified;
      }

      logger.d("activities loading from cloud or cache");

      var cloudActivities = await collection.whereGreaterThan(
          jsonLastModifiedFB, lastModifiedLocal);

      logger.d("${cloudActivities.length} activities firestore reads");

      List<Activity> onlineActivities = [];

      for (var doc in cloudActivities) {
        onlineActivities.add(Activity.fromJsonFB(doc.data, importID: doc.id));
      }

      for (Activity onlineActivity in onlineActivities) {
        activitiesFB
            .removeWhere((activity) => onlineActivity.id == activity.id);
      }

      activitiesFB.addAll(onlineActivities);

      logger.d("${onlineActivities.length} activities added from cloud");
    }

    _sortActivities(activitiesFB);

    // important to define source
    activitiesFB = activitiesFB.map((activity) {
      activity.setPublic(public);
      return activity;
    }).toList();

    return activitiesFB;
  }

  // helper

  Future<bool> isDuplicateFB(Activity activity) async {
    DocCollection collection;

    if (activity.public) {
      collection = publicActivitiesCollection;
    } else {
      collection = userActivitiesCollection;
    }

    var querySnapshot =
        await collection.whereEquals(jsonActivityName, activity.name);
    logger.d(
        "${querySnapshot.length} activities firestore reads for duplicate check");

    return querySnapshot.isNotEmpty;
  }

  Future<bool> isExistingPublicWorkoutFB(
      Activity activity, Workout workout) async {
    try {
      final querySnapshot = await publicActivitiesCollection.whereEquals(
          jsonActivityName, activity.name);
      logger.d(
          "${querySnapshot.length} activities firestore reads for workout duplicate check");
      for (final doc in querySnapshot) {
        final workouts = (doc.data[jsonWorkouts] as List<dynamic>?) ?? [];
        if (workouts.any((w) => w[jsonWorkoutName] == workout.name)) {
          return true;
        }
      }
      return false;
    } catch (e) {
      logger.e("Failed to check workout duplicate: $e");
      return false; // fail open
    }
  }

  bool isInUserWorkouts(Activity activity, Workout workout,
      {Exercise? exercise, Field? field}) {
    Activity presetActivity = getActivity(activity.name, false);

    if (presetActivity.name.isNotEmpty) {
      Workout presetWorkout = presetActivity.getWorkout(workout.name, false);
      if (presetWorkout.name.isNotEmpty) {
        if (exercise == null) {
          if (presetWorkout.exercises.map((e) => e.name).toList().toString() !=
              workout.exercises.map((e) => e.name).toList().toString()) {
            return false;
          } else {
            for (Exercise exercise in workout.exercises) {
              if (presetWorkout.exercises.any((e) => e.name == exercise.name)) {
                if (exercise.fields
                        .map((f) => f.toJson())
                        .toList()
                        .toString() !=
                    presetWorkout.exercises
                        .firstWhere((e) => e.name == exercise.name)
                        .fields
                        .map((f) => f.toJson())
                        .toList()
                        .toString()) {
                  return false;
                }
              }
            }
            return true;
          }
        } else if (field != null) {
          Exercise presetExercise = presetWorkout.getExercise(exercise.name);
          if (presetExercise.name.isNotEmpty) {
            return presetExercise.fields.any((f) => f.name == field.name);
          }
        } else {
          Exercise presetExercise = presetWorkout.getExercise(exercise.name);
          if (presetExercise.name.isNotEmpty) {
            if (presetExercise.fields
                    .map((f) => f.toJson())
                    .toList()
                    .toString() !=
                exercise.fields.map((f) => f.toJson()).toList().toString()) {
              return false;
            } else {
              return true;
            }
          }
        }
      }
    }
    return false;
  }

  bool isInUserBoards(Board board) {
    Activity presetActivity = getActivity(jsonActivityTypeTrainingBoard, false);

    for (Board presetBoard in presetActivity.boards) {
      if (presetBoard.name == board.name) {
        return true;
      }
    }

    return false;
  }

  int length(bool public) {
    return _activities(public).length;
  }

  // activities

  List<Activity> get userActivities {
    List<Activity> activities = [];
    for (Activity activity in _userActivities) {
      activities.add(activity.copyWith());
    }
    return activities;
  } // creates a copy

  List<Activity> get publicActivities {
    List<Activity> activities = [];
    for (Activity activity in _publicActivities) {
      activities.add(activity.copyWith());
    }
    return activities;
  } // creates a copy

  List<String> getActivityNames(bool public) {
    return _activities(public).map((activity) => activity.name).toList();
  }

  Activity getActivity(
    String name,
    bool public,
  ) {
    if (_activities(public).where((activity) => activity.name == name).length >
        1) {
      logger.w('Preset $public activities has multiple activities named $name');
    }
    if (_activities(public).any((activity) => activity.name == name)) {
      return _activities(public)
          .firstWhere((activity) => activity.name == name)
          .copyWith();
    } else {
      return Activity("");
    }
  }

  Activity _getActivity(Activity activity) {
    if (activity.public) {
      if (_publicActivities
              .where((searchActivity) => searchActivity.name == activity.name)
              .length >
          1) {
        logger.w(
            'Preset ${activity.public} activities has multiple activities named ${activity.name}');
      }
      if (_publicActivities
          .any((searchActivity) => searchActivity.name == activity.name)) {
        return _publicActivities.firstWhere(
            (searchActivity) => searchActivity.name == activity.name);
      } else {
        return Activity("").copyWith(public: true);
      }
    } else {
      if (_userActivities
              .where((searchActivity) => searchActivity.name == activity.name)
              .length >
          1) {
        logger.w(
            'Preset ${activity.public} activities has multiple activities named ${activity.name}');
      }
      if (_userActivities
          .any((searchActivity) => searchActivity.name == activity.name)) {
        return _userActivities.firstWhere(
            (searchActivity) => searchActivity.name == activity.name);
      } else {
        return Activity("").copyWith(public: false);
      }
    }
  }

  Activity _getUserActivity(Activity activity) {
    if (_userActivities
            .where((searchActivity) => searchActivity.name == activity.name)
            .length >
        1) {
      logger.w(
          'Preset user activities has multiple activities named ${activity.name}');
    }
    // creates user activity if it does not exist
    if (!_userActivities
        .any((searchActivity) => searchActivity.name == activity.name)) {
      // is that not super strange?
      logger
          .w('WARNING! Creates user activity ${activity.name}. SUPER STRANGE!');
      _userActivities.add(Activity(activity.name));
      // was this:
      // Activity userActivity = activity.copyWith();
      // userActivity.public = false;
      // _userActivities.add(userActivity);
    }
    return _userActivities
        .firstWhere((searchActivity) => searchActivity.name == activity.name);
  }

  /// Loads activities from the local cache and, unless [cacheOnly] is set, also
  /// fetches the delta from the server. At startup we pass [cacheOnly] so an
  /// unreachable network can never block the UI — [listenToActivities] then
  /// streams in any server changes in the background.
  Future<void> getActivitiesFB({bool cacheOnly = false}) async {
    logger.d("user activities loading START");
    _userActivities =
        await _getActivitiesCollectionFB(public: false, cacheOnly: cacheOnly);
    logger.d("user activities loading DONE");
    logger.d("public activities loading START");
    _publicActivities =
        await _getActivitiesCollectionFB(public: true, cacheOnly: cacheOnly);
    logger.d("public activities loading DONE");
    notifyListeners();
  }

  Future<void> addActivitiesFB(bool public) async {
    for (Activity activity in _activities(public)) {
      bool duplicate = await isDuplicateFB(activity);
      if (!duplicate) {
        addActivityFB(activity);
      } else {
        logger.w("activity ${activity.name} duplicate");
      }
    }
    await getActivitiesFB();
  }

  addActivityFB(Activity activity) {
    logger.d("activity ${activity.name} add to firebase START");

    DocCollection collection;

    if (activity.public) {
      collection = publicActivitiesCollection;
    } else {
      collection = userActivitiesCollection;
    }

    if (activity.name.isNotEmpty) {
      if (activity.id.isEmpty) {
        activity.id = collection.newId();
        unawaited(collection
            .set(activity.id,
                activity.toJsonFB(saveAsPreset: true, updateTimeStamp: true))
            .catchError((error) => logger.e("Failed to sync: $error")));
      } else {
        unawaited(collection
            .set(activity.id,
                activity.toJsonFB(saveAsPreset: true, updateTimeStamp: true))
            .catchError((error) => logger.e("Failed to sync: $error")));
      }
      logger.d("activity ${activity.name} add to firebase DONE");
      notifyListeners();
    } else {
      logger.w("activity ${activity.name} add to firebase NOT DONE");
    }
  }

  changeActivityName(Activity activity, String newName) async {
    if (activity.name != newName && newName.isNotEmpty) {
      Activity changeActivity = activity.copyWith();
      changeActivity.name = newName;
      addActivityFB(changeActivity);
    }
  }

  // always creates a user workout
  duplicateWorkout(Activity activity, Workout workout, String newName) async {
    if (newName.isNotEmpty && newName != workout.name) {
      activity = _getUserActivity(activity);

      if (_getUserActivity(activity).getWorkoutNames().contains(newName)) {
        logger
            .w("Workout with name $newName already exists in ${activity.name}");
        return;
      }

      Workout duplicatedWorkout = workout.toUser().copyWith(name: newName);

      activity.addWorkout(duplicatedWorkout);

      addActivityFB(activity);

      logger.d(
          "Workout ${workout.name} duplicated as $newName in ${activity.name}");
    }
  }

  removeActivityFB(Activity activity) {
    logger.d("activity ${activity.name} remove from firebase START");
    if (activity.id.isNotEmpty) {
      DocCollection collection;

      if (activity.public) {
        collection = publicActivitiesCollection;
      } else {
        collection = userActivitiesCollection;
      }
      unawaited(_deleteActivityWithFlags(collection, activity));

      logger.d("activity ${activity.name} remove from firebase DONE");
    } else {
      logger.w("activity ${activity.name} remove from firebase NOT DONE");
    }
  }

  Future<void> _deleteActivityWithFlags(
      DocCollection collection, Activity activity) async {
    if (activity.public) {
      final flagsCollection =
          collection.subcollection(activity.id, firebaseFlags);
      final flags = await flagsCollection.getAll().catchError((error) {
        logger.e("Failed to load flags for deletion: $error");
        return Future<List<Doc>>.error(error);
      });
      for (final doc in flags) {
        await flagsCollection
            .delete(doc.id)
            .catchError((error) => logger.e("Failed to delete flag: $error"));
      }
    }
    await collection
        .delete(activity.id)
        .catchError((error) => logger.e("Delete failed: $error"));
  }

  // counts for filter chips
  int get publicActivityCount => _publicActivities.length;

  int get userActivityCount => _userActivities.length;

  int get flaggedActivityCount => _flaggedActivities.length;

  List<FlaggedActivity> get flaggedActivities =>
      List.unmodifiable(_flaggedActivities);

  Future<void> loadFlaggedActivitiesFB() async {
    final result = <FlaggedActivity>[];
    for (final activity in _publicActivities) {
      if (activity.id.isEmpty) continue;
      final snap = await publicActivitiesCollection
          .subcollection(activity.id, firebaseFlags)
          .getAll(orderBy: jsonTimestamp);
      if (snap.isNotEmpty) {
        result.add(FlaggedActivity(activity, snap.map((d) => d.data).toList()));
      }
    }
    result.sort((a, b) => b.flagCount.compareTo(a.flagCount));
    _flaggedActivities = result;
    notifyListeners();
  }

  // pending activity

  List<PendingActivity> get pendingActivities {
    List<PendingActivity> pendingActivities = [];
    for (PendingActivity pendingActivity in _pendingActivities) {
      pendingActivities.add(pendingActivity.copyWith());
    }
    return pendingActivities;
  } //

  void listenToPendingActivities() {
    _pendingActivitiesSubscription?.cancel();

    _pendingActivitiesSubscription =
        pendingActivitiesCollection.watch().listen((changes) {
      for (var change in changes) {
        try {
          final pendingActivity =
              PendingActivity.fromJsonFB(change.doc.data, change.doc.id);

          switch (change.type) {
            case DocChangeType.added:
            case DocChangeType.modified:
              final index =
                  _pendingActivities.indexWhere((p) => p.id == change.doc.id);
              if (index != -1) {
                _pendingActivities[index] = pendingActivity;
              } else {
                _pendingActivities.add(pendingActivity);
              }
              break;
            case DocChangeType.removed:
              _pendingActivities.removeWhere((p) => p.id == change.doc.id);
              break;
          }
        } catch (e) {
          logger.e("Failed to parse pending activity ${change.doc.id}: $e");
        }
      }
      notifyListeners();
    }, onError: (error) {
      logger.e("Pending activities stream error: $error");
    });
  }

  Future<void> addPendingActivityFB(PendingActivity pendingActivity) async {
    // I don't think that is needed anymore as json does not save public
    pendingActivity.activity.setPublic(true);

    await pendingActivitiesCollection
        .add(pendingActivity.toJsonFB())
        .catchError((error) {
      logger.e("Failed to add pending activity: $error");
      throw error;
    });
  }

  /// Adds [workout] to the public activity named like [activity], or creates
  /// that public activity if there is none yet.
  ///
  /// Queries Firestore (the server when online) rather than the in-memory
  /// list, so a stale list can't lead to a second public activity with the
  /// same name: lookups by name only ever see the first one.
  ///
  /// An existing activity is written back exactly as stored, with only the
  /// workout appended and LastModified updated: the Firestore rules let
  /// non-admins make that change and no other.
  Future<void> publishWorkoutDirectlyFB(
      Activity activity, Workout workout, String uid, String notes) async {
    final publicWorkout = workout.copyWith(public: true);
    final existing = await publicActivitiesCollection.whereEquals(
        jsonActivityName, activity.name);
    final String activityId;
    if (existing.isEmpty) {
      final newActivity = Activity(activity.name, setPublic: true)
        ..addWorkout(publicWorkout);
      addActivityFB(newActivity);
      activityId = newActivity.id;
    } else {
      if (existing.length > 1) {
        logger.w('${existing.length} public activities named '
            '${activity.name}, adding to ${existing.first.id}');
      }
      final doc = existing.first;
      final workouts = List<dynamic>.of(
          (doc.data[jsonWorkouts] as List<dynamic>?) ?? const []);
      workouts.add(publicWorkout.toJson(saveAsPreset: true));
      activityId = doc.id;
      unawaited(publicActivitiesCollection
          .set(doc.id, {
            ...doc.data,
            jsonWorkouts: workouts,
            jsonLastModifiedFB: DateTime.now(),
          })
          .catchError((error) =>
              logger.e("Failed to publish workout: $error")));
    }
    unawaited(EventsProvider.recordFB(
      type: jsonEventTypeDirectPublish,
      uid: uid,
      itemId: activityId,
      itemType: jsonEventItemTypeActivity,
      name: "${activity.name} · ${workout.name}",
      notes: notes,
    ));
  }

  Future<void> addFlagFB(String activityId, String uid, String note) async {
    try {
      await publicActivitiesCollection
          .subcollection(activityId, firebaseFlags)
          .add({jsonUID: uid, jsonNotes: note, jsonTimestamp: DateTime.now()});
    } catch (e) {
      logger.e("Failed to add activity flag: $e");
      rethrow;
    }
  }

  Future<int> getFlagCountFB(String activityId) async {
    final snapshot = await publicActivitiesCollection
        .subcollection(activityId, firebaseFlags)
        .getAll();
    return snapshot.length;
  }

  removePendingActivityFB(PendingActivity pendingActivity) {
    logger.d(
        "pending activity ${pendingActivity.activity.name} remove from firebase START");
    if (pendingActivity.id.isNotEmpty) {
      unawaited(pendingActivitiesCollection
          .delete(pendingActivity.id)
          .catchError((error) =>
              logger.e("Failed to delete pending activity: $error")));
      logger.d(
          "pending activity ${pendingActivity.activity.name} remove from firebase DONE");
    } else {
      logger.d(
          "pending activity ${pendingActivity.activity.name} remove from firebase NOT DONE");
    }
    _pendingActivities.removeWhere((p) => p.id == pendingActivity.id);
    notifyListeners();
  }

  // workouts

  addWorkout(Activity activity, Workout workout) async {
    if (workout.name.isNotEmpty) {
      Activity presetActivity;
      if (workout.public) {
        presetActivity = _getActivity(activity);
      } else {
        presetActivity = _getUserActivity(activity);
      }
      presetActivity.addWorkout(workout);
      addActivityFB(presetActivity);
    }
  }

  replaceWorkoutFB(Activity activity, Workout workout) {
    if (workout.name.isNotEmpty) {
      final presetActivity =
          workout.public ? _getActivity(activity) : _getUserActivity(activity);
      presetActivity.removeWorkout(workout.name, workout.public);
      presetActivity.addWorkout(workout);
      addActivityFB(presetActivity);
    }
  }

  changeWorkoutName(Activity activity, Workout workout, String newName) async {
    if (newName != workout.name && newName != "") {
      Activity presetActivity;
      if (workout.public) {
        presetActivity = _getActivity(activity);
      } else {
        presetActivity = _getUserActivity(activity);
      }
      presetActivity.getWorkout(workout.name, workout.public).name = newName;
      addActivityFB(presetActivity);
    }
  }

  // changeWorkout(Activity activity, Workout workout) async {
  //   Activity presetActivity;
  //   if (workout.public) {
  //     presetActivity = _getActivity(activity);
  //   } else {
  //     presetActivity = _getUserActivity(activity);
  //   }
  //   presetActivity.changeWorkout(workout);
  //   addActivityFB(presetActivity);
  // }

  removeWorkout(Activity activity, Workout workout) async {
    Activity presetActivity;

    if (workout.public) {
      presetActivity = _getActivity(activity);
    } else {
      presetActivity = _getUserActivity(activity);
    }
    presetActivity.removeWorkout(workout.name, workout.public);
    addActivityFB(presetActivity);
  }

  saveDefaultUserWorkout(Activity activity, Workout workout) async {
    // this creates an activity on the go if it does not exist yet
    Activity presetActivity = _getUserActivity(activity);

    // make it a user copy to be sure
    Workout newWorkout = workout.toUser();

    // replace any existing preset with exactly what is in the session
    presetActivity.removeWorkout(newWorkout.name, newWorkout.public);
    presetActivity.addWorkout(newWorkout);

    addActivityFB(presetActivity);
  }

  // exercise

  addExercise(Activity activity, Workout workout, Exercise exercise,
      {bool update = true}) async {
    if (exercise.name.isNotEmpty) {
      Activity presetActivity;
      if (workout.public) {
        presetActivity = _getActivity(activity);
      } else {
        presetActivity = _getUserActivity(activity);
      }
      presetActivity
          .getWorkout(workout.name, workout.public)
          .addExercise(exercise);
      if (update) addActivityFB(presetActivity);
    }
  }

  removeExercise(Activity activity, Workout workout, Exercise exercise,
      {bool update = true}) async {
    try {
      Activity presetActivity;
      if (workout.public) {
        presetActivity = _getActivity(activity);
      } else {
        presetActivity = _getUserActivity(activity);
      }
      presetActivity
          .getWorkout(workout.name, workout.public)
          .removeExercise(exercise.name);
      if (update) addActivityFB(presetActivity);
    } catch (e) {
      logger.e("removeExercise error: ${e.toString()}");
    }
  }

  changeExerciseName(Activity activity, Workout workout, Exercise exercise,
      String newName) async {
    Activity presetActivity;
    if (workout.public) {
      presetActivity = _getActivity(activity);
    } else {
      presetActivity = _getUserActivity(activity);
    }
    if (newName != exercise.name && newName != "") {
      presetActivity
          .getWorkout(workout.name, workout.public)
          .getExercise(exercise.name)
          .name = newName;
      addActivityFB(presetActivity);
    }
  }

  changeExercise(Activity activity, Workout workout, Exercise exercise) async {
    Activity presetActivity;
    if (workout.public) {
      presetActivity = _getActivity(activity);
    } else {
      presetActivity = _getUserActivity(activity);
    }
    int index = presetActivity
        .getWorkout(workout.name, workout.public)
        .exercises
        .indexOf(presetActivity
            .getWorkout(workout.name, workout.public)
            .getExercise(exercise.name));
    presetActivity
        .getWorkout(workout.name, workout.public)
        .removeExercise(exercise.name);
    presetActivity
        .getWorkout(workout.name, workout.public)
        .exercises
        .insert(index, exercise);
    addActivityFB(presetActivity);
  }

  // fields

  addField(Activity activity, Workout workout, Exercise exercise,
      Field field) async {
    if (field.name.isNotEmpty) {
      Activity presetActivity;
      // workout is deciding if public or user
      if (workout.public) {
        presetActivity = _getActivity(activity);
      } else {
        presetActivity = _getUserActivity(activity);
      }
      if (!presetActivity
          .getWorkout(workout.name, workout.public)
          .getExercise(exercise.name)
          .fields
          .any((existingField) => existingField.name == field.name)) {
        presetActivity
            .getWorkout(workout.name, workout.public)
            .getExercise(exercise.name)
            .fields
            .add(field);
        addActivityFB(presetActivity);
      }
    }
  }

  removeField(Activity activity, Workout workout, Exercise exercise,
      Field field) async {
    Activity presetActivity;
    // workout is deciding if public or user
    if (workout.public) {
      presetActivity = _getActivity(activity);
    } else {
      presetActivity = _getUserActivity(activity);
    }
    presetActivity
        .getWorkout(workout.name, workout.public)
        .getExercise(exercise.name)
        .removeField(field.name);
    addActivityFB(presetActivity);
  }

  changeField(Activity activity, Workout workout, Exercise exercise,
      Field field, Field newField) async {
    Activity presetActivity;
    // workout is deciding if public or user
    if (workout.public) {
      presetActivity = _getActivity(activity);
    } else {
      presetActivity = _getUserActivity(activity);
    }
    if (newField.name.isNotEmpty) {
      int index = presetActivity
          .getWorkout(workout.name, workout.public)
          .getExercise(exercise.name)
          .fields
          .indexOf(presetActivity
              .getWorkout(workout.name, workout.public)
              .getExercise(exercise.name)
              .getField(field.name));
      presetActivity
          .getWorkout(workout.name, workout.public)
          .getExercise(exercise.name)
          .removeField(field.name);
      presetActivity
          .getWorkout(workout.name, workout.public)
          .getExercise(exercise.name)
          .fields
          .insert(index, newField);
      addActivityFB(presetActivity);
    }
  }

  // boards

  addBoard(Activity activity, Board board) async {
    if (board.name.isNotEmpty) {
      final Activity presetActivity =
          board.public ? _getActivity(activity) : _getUserActivity(activity);
      presetActivity.addBoard(board);
      addActivityFB(presetActivity);
    }
  }

  removeBoard(Activity activity, Board board) async {
    final Activity presetActivity =
        board.public ? _getActivity(activity) : _getUserActivity(activity);
    presetActivity.removeBoard(board.name, board.public);
    addActivityFB(presetActivity);
  }

  changeBoardName(Activity activity, Board board, String newName) async {
    if (newName != board.name && newName.isNotEmpty) {
      final Activity presetActivity =
          board.public ? _getActivity(activity) : _getUserActivity(activity);
      presetActivity.getBoard(board.name, board.public).name = newName;
      addActivityFB(presetActivity);
    }
  }

  changeBoard(Activity activity, Board board) async {
    if (board.public) {
      final Activity presetActivity = _getActivity(activity);
      presetActivity.removeBoard(board.name, board.public);
      presetActivity.addBoard(board);
      addActivityFB(presetActivity);
    } else {
      // gradingsystem change directly changes the board currently
      // we don't check earlier if the board is from a public board
      final Activity presetActivity = _getUserActivity(activity);
      if (presetActivity.boards
          .any((userBoard) => userBoard.name == board.name)) {
        presetActivity.removeBoard(board.name, board.public);
        presetActivity.addBoard(board);
        addActivityFB(presetActivity);
      }
    }
  }

  // memory and file handling

  readUserFileToMemory({String filepath = ""}) async {
    if (filepath.isEmpty) filepath = await path(fileActivities);
    Map activitiesMap = await read(filepath);

    logger.d("activities read from file to memory");

    List<Activity> activities = [];
    activitiesMap.forEach((name, map) {
      Map activity = jsonDecode(jsonEncode(map));
      activity[jsonActivityName] = name;
      activities.add(Activity.fromJsonFB(activity));
    });

    logger.d("activities loaded from file to memory: ${activities.length}");

    _userActivities = activities;
  }

  deleteActivitiesInMemory() {
    _userActivities = [];
    _publicActivities = [];
  }

  /// Adds the activities in an exported activities file that the user does
  /// not have yet (same id or same name) and returns how many were added.
  Future<int> readUserFileToFB({String filepath = ""}) async {
    if (filepath.isEmpty) filepath = await path(fileActivities);
    Map activities = await read(filepath);

    logger.d("read activities from file to firebase START");

    List<Activity> activitiesList = [];

    activities.forEach((id, map) {
      if (map.runtimeType != String) {
        Map<String, dynamic> activity = jsonDecode(jsonEncode(map));
        activitiesList.add(Activity.fromJsonFB(activity, importID: id));
      }
    });

    List<Activity> toIngestActivities = [];

    // Activities are looked up by name, so a second one with the same name
    // would be ambiguous.
    for (Activity activity in activitiesList) {
      if (activity.name.isNotEmpty &&
          !_userActivities.any((searchActivity) =>
              searchActivity.id == activity.id ||
              searchActivity.name == activity.name) &&
          !toIngestActivities.any((a) => a.name == activity.name)) {
        toIngestActivities.add(activity.copyWith(public: false));
      }
    }

    for (Activity activity in toIngestActivities) {
      addActivityFB(activity);
    }

    logger.d("read activities from file to firebase DONE");
    return toIngestActivities.length;
  }

  Future<void> writeUserToFile() async {
    Map temp = {};

    for (Activity activity in _userActivities) {
      temp[activity.id] =
          activity.toJsonFB(saveAsPreset: true, updateTimeStamp: false);
      temp[activity.id].remove(jsonLastModifiedFB);
      temp[activity.id].remove(jsonID);
    }

    await writeJson(temp, fileActivities);
  }

  // other

  Future<void> updateUser(AppUser appUser) async {
    if (!dataLoading && appUser.loggedIn) {
      logger.d("activities updateUser START");

      dataLoading = true;

      try {
        user = appUser;
        userActivitiesCollection = backend
            .collection("$firebaseUsers/${appUser.uid}/$firebaseActivities");
        deleteActivitiesInMemory();

        await _userActivitiesSubscription?.cancel();
        await _publicActivitiesSubscription?.cancel();
        _userActivitiesSubscription = null;
        _publicActivitiesSubscription = null;

        await getActivitiesFB(cacheOnly: true);

        listenToActivities();
      } finally {
        dataLoading = false;
        notifyListeners();
      }

      logger.d("activities updateUser DONE");
    }
  }

  void listenToActivities() {
    _userActivitiesSubscription?.cancel();
    _publicActivitiesSubscription?.cancel();

    _userActivitiesSubscription = userActivitiesCollection
        .watch(orderBy: jsonLastModifiedFB, descending: true)
        .listen((changes) {
      for (var change in changes) {
        final activity =
            Activity.fromJsonFB(change.doc.data, importID: change.doc.id);
        activity.setPublic(false);

        switch (change.type) {
          case DocChangeType.added:
          case DocChangeType.modified:
            final index =
                _userActivities.indexWhere((a) => a.id == activity.id);
            if (index != -1) {
              _userActivities[index] = activity;
            } else {
              _userActivities.add(activity);
            }
            break;
          case DocChangeType.removed:
            _userActivities.removeWhere((a) => a.id == activity.id);
            break;
        }
        logger.d("${activity.name} synced from firebase");
      }
      _sortActivities(_userActivities);
      notifyListeners();
    }, onError: (error) {
      logger.e("User activities stream error: $error");
    });

    _publicActivitiesSubscription = publicActivitiesCollection
        .watch(orderBy: jsonLastModifiedFB, descending: true)
        .listen((changes) {
      for (var change in changes) {
        final activity =
            Activity.fromJsonFB(change.doc.data, importID: change.doc.id);
        activity.setPublic(true);

        switch (change.type) {
          case DocChangeType.added:
          case DocChangeType.modified:
            final index =
                _publicActivities.indexWhere((a) => a.id == activity.id);
            if (index != -1) {
              _publicActivities[index] = activity;
            } else {
              _publicActivities.add(activity);
            }
            break;
          case DocChangeType.removed:
            _publicActivities.removeWhere((a) => a.id == activity.id);
            break;
        }
        logger.d("${activity.name} synced from firebase");
      }
      _sortActivities(_publicActivities);
      notifyListeners();
    }, onError: (error) {
      logger.e("Public activities stream error: $error");
    });
  }

  @override
  void dispose() {
    _userActivitiesSubscription?.cancel();
    _publicActivitiesSubscription?.cancel();
    _pendingActivitiesSubscription?.cancel();
    _userActivitiesSubscription = null;
    _publicActivitiesSubscription = null;
    _pendingActivitiesSubscription = null;
    super.dispose();
  }
}
