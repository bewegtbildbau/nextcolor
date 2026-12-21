//all the data from sessions

import 'dart:async';
import 'dart:convert';

import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/utils/error_reporting.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_workout.dart';

import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/constants/constants_json.dart';

import '../utils/file_helper.dart';

import 'package:nextcolor/constants/constants_general.dart';

import '../utils/helper.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/models/core_location.dart';

/// A chart line: the field name and whether its values are times in seconds.
typedef ChartFieldKey = ({String name, bool isTime});

class Sessions extends ChangeNotifier {
  AppUser user = AppUser();
  bool dataLoading = false;

  List<Session> _sessions = [];

  late DocCollection userSessionsCollection;

  StreamSubscription? _sessionsSubscription;

  // Session locations grouped by place, see [Location.isSameAs]. Built on
  // demand and reset whenever the sessions change.
  List<List<Location>>? _locationGroups;
  Map<String, List<Location>>? _locationGroupsBySignature;

  @override
  void notifyListeners() {
    _resetLocationGroups();
    super.notifyListeners();
  }

  void _resetLocationGroups() {
    _locationGroups = null;
    _locationGroupsBySignature = null;
  }

  static String _locationSignature(Location l) =>
      "${l.name}|${l.city}|${l.country}|${l.mapPosition.latitude}|${l.mapPosition.longitude}";

  List<List<Location>> get _groups {
    if (_locationGroups != null) return _locationGroups!;

    final groups = <List<Location>>[];
    final bySignature = <String, List<Location>>{};
    // newest first, so a group's first member is the place's current version
    final sorted = List<Session>.from(_sessions)
      ..sort((a, b) => b.date.compareTo(a.date));

    for (final session in sorted) {
      final location = session.location;
      final signature = _locationSignature(location);
      if (bySignature.containsKey(signature)) continue;

      // "same place" isn't transitive (renamed, then moved), so a location
      // can link groups that didn't match each other before
      final matching =
          groups.where((g) => g.any((m) => m.isSameAs(location))).toList();
      final List<Location> group;
      if (matching.isEmpty) {
        group = [];
        groups.add(group);
      } else {
        group = matching.first;
        for (final other in matching.skip(1)) {
          group.addAll(other);
          groups.remove(other);
          for (final m in other) {
            bySignature[_locationSignature(m)] = group;
          }
        }
      }
      group.add(location);
      bySignature[signature] = group;
    }

    _locationGroupsBySignature = bySignature;
    return _locationGroups = groups;
  }

  List<Location>? _groupOf(Location location) {
    final groups = _groups;
    return _locationGroupsBySignature![_locationSignature(location)] ??
        groups.where((g) => g.any((m) => m.isSameAs(location))).firstOrNull;
  }

  /// Key of the place [location] belongs to. Sessions at the same place share
  /// a key, even when the place was renamed or moved in between.
  String locationKey(Location location) {
    final current = _groupOf(location)?.first ?? location;
    return "${current.name}|${current.city}|${current.country}";
  }

  /// Current name of the place [location] belongs to: the name used in its
  /// newest session.
  String locationName(Location location) =>
      (_groupOf(location)?.first ?? location).name;

  /// Current name of the place with the [locationKey] [key].
  String locationNameOfKey(String key) =>
      _groups
          .where((g) => locationKey(g.first) == key)
          .firstOrNull
          ?.first
          .name ??
      key.split("|").first;

  /// True if [a] and [b] are the same place, see [locationKey].
  bool isSameLocation(Location a, Location b) =>
      locationKey(a) == locationKey(b);

  int length() {
    return _sessions.length;
  }

  List<Session> get sessions {
    List<Session> sessions = [];
    for (Session session in _sessions) {
      sessions.add(session.copyWith());
    }
    return sessions;
  }

  Sessions();

  Session getSession(String id) {
    Session session;

    if (_sessions.where((searchSession) => searchSession.id == id).length > 1) {
      logger.w('sessions has multiple sessions with $id');
    }
    if (_sessions.any((searchSession) => searchSession.id == id)) {
      session = _sessions.firstWhere((element) => element.id == id).copyWith();
      session.focusActivity = Activity("");
      session.focusWorkout = Workout("");
      session.focusBoard = Board("");

      return session;
    }

    return Session();
  }

  /// True if a session already contains [activityName] (case-insensitive) at
  /// the same date and time, compared to the minute. Used to warn about
  /// importing the same activity file twice.
  bool activityExistsAt(String activityName, DateTime dateTime) {
    final name = activityName.trim().toLowerCase();
    final t = dateTime.toLocal();
    return _sessions.any((session) {
      final d = session.date.toLocal();
      return d.year == t.year &&
          d.month == t.month &&
          d.day == t.day &&
          d.hour == t.hour &&
          d.minute == t.minute &&
          session.activities.any((a) => a.name.trim().toLowerCase() == name);
    });
  }

  bool sessionExists(String id) {
    return _sessions.any((searchSession) => searchSession.id == id);
  }

  List<Activity> getTopActivitiesWithTopWorkouts(Location? location) {
    Location searchLocation = location ?? Location("");
    Map<String, int> activityCount = {};
    DateTime now = DateTime.now();

    for (Session session in _sessions) {
      if ((searchLocation.name.isEmpty ||
              searchLocation.isSameAs(session.location)) &&
          now.difference(session.date).inDays <= recentDays) {
        for (Activity activity in session.activities) {
          activityCount[activity.name] =
              (activityCount[activity.name] ?? 0) + 1;
        }
      }
    }

    List<MapEntry<String, int>> topActivityNames = activityCount.entries
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    List<String> topActivitiesNames = topActivityNames
        .take(maxInitialActivities)
        .map((entry) => entry.key)
        .toList();

    List<Activity> result = [];

    for (String activityName in topActivitiesNames) {
      List<Workout> topWorkouts = getTopWorkouts(activityName, searchLocation);

      List<Board> recentBoards = [];

      if (activityName == jsonActivityTypeTrainingBoard) {
        recentBoards =
            getTopBoards(searchLocation).map((b) => b.toUser()).toList();
      }

      Activity topActivity = Activity(activityName);

      if (recentBoards.isNotEmpty) {
        topActivity.boards.addAll(recentBoards);
      }

      topActivity.addWorkouts(topWorkouts);

      result.add(topActivity.copyWith(previous: true));
    }

    return result;
  }

  List<Board> getTopBoards(Location searchLocation) {
    DateTime now = DateTime.now();

    List<Board> allBoards = [];

    for (Session session in _sessions) {
      if ((searchLocation.name.isEmpty ||
          searchLocation.isSameAs(session.location))) {
        if (now.difference(session.date).inDays > recentDays) {
          continue;
        }
        for (Activity activity in session.activities) {
          if (activity.name == jsonActivityTypeTrainingBoard) {
            for (Board board in activity.boards) {
              allBoards.add(board);
            }
          }
        }
      }
    }

    Map<String, int> boardCount = {};
    for (var board in allBoards) {
      boardCount[board.name] = (boardCount[board.name] ?? 0) + 1;
    }

    List<MapEntry<String, int>> topBoardNames = boardCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    List<Board> topBoards = topBoardNames
        .take(maxInitialBoards)
        .map((entry) => Board(entry.key))
        .toList();

    for (int i = 0; i < topBoards.length; i++) {
      Board? fullBoard = allBoards.firstWhere(
          (b) => b.name == topBoards[i].name,
          orElse: () => topBoards[i]);
      // a recent board is a template only, its sents belong to the old session
      topBoards[i] = fullBoard.copyWith(previous: true, sents: []);
    }

    return topBoards;
  }

  List<Workout> getTopWorkouts(String activityName, Location searchLocation) {
    DateTime now = DateTime.now();

    List<Workout> allWorkouts = [];

    for (Session session in _sessions) {
      if ((searchLocation.name.isEmpty ||
          searchLocation.isSameAs(session.location))) {
        if (now.difference(session.date).inDays > recentDays) {
          continue;
        }
        for (Activity activity in session.activities) {
          if (activityName == activity.name) {
            for (Workout workout in activity.workouts) {
              allWorkouts.add(workout);
            }
          }
        }
      }
    }

    Map<String, int> workoutCount = {};
    for (var workout in allWorkouts) {
      workoutCount[workout.name] = (workoutCount[workout.name] ?? 0) + 1;
    }

    List<MapEntry<String, int>> topWorkoutNames = workoutCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    List<Workout> topWorkouts = topWorkoutNames
        .take(maxInitialWorkouts)
        .map((entry) => Workout(entry.key))
        .toList();

    for (int i = 0; i < topWorkouts.length; i++) {
      final matchingWorkout = allWorkouts.firstWhere(
        (workout) => workout.name == topWorkouts[i].name,
      );
      topWorkouts[i] = matchingWorkout.copyWith();
    }
    return topWorkouts;
  }

  Location getLastLocation() {
    if (_sessions.isNotEmpty) {
      return _sessions.first.location.copyWith();
    }
    return Location("");
  }

  List<Location> getRecentLocations(int amount) {
    List<Location> locationsList = [];

    for (int i = 0;
        locationsList.length < amount && _sessions.length > i;
        i++) {
      if (!locationsList.any((location) =>
          isSameLocation(location, _sessions.elementAt(i).location))) {
        locationsList
            .add(_sessions.elementAt(i).location.copyWith(previous: true));
      }
    }

    return locationsList;
  }

  /// Loads sessions from the local cache and, unless [cacheOnly] is set, also
  /// fetches the delta from the server. At startup we pass [cacheOnly] so an
  /// unreachable network can never block the UI — [listenToSessions] then
  /// streams in any server changes in the background.
  Future<void> getSessionsFB({bool cacheOnly = false}) async {
    DateTime lastModifiedLocal = DateTime.fromMillisecondsSinceEpoch(0);

    logger.d("sessions loading from cache START");

    var cacheSessions = await userSessionsCollection.getAll(
        orderBy: jsonLastModifiedFB,
        descending: true,
        source: ReadSource.cache);

    logger.d("sessions loading from cache DONE");

    List<Session> cachedSessions = [];

    for (var doc in cacheSessions) {
      cachedSessions.add(Session.fromJsonFB(doc.data, importID: doc.id));
    }
    _sessions = cachedSessions;

    logger.d("${_sessions.length} sessions added from cache");

    if (!cacheOnly) {
      if (_sessions.isNotEmpty) {
        lastModifiedLocal = _sessions.first.lastModified;
      }

      logger.d("sessions loading from cloud or cache");

      // this is not specified as source: Source.server anymore to have it work when offline
      var cloudSessions = await userSessionsCollection.whereGreaterThan(
          jsonLastModifiedFB, lastModifiedLocal);
      logger.d("${cloudSessions.length} sessions firestore reads");

      List<Session> onlineSessions = [];

      for (var doc in cloudSessions) {
        onlineSessions.add(Session.fromJsonFB(doc.data, importID: doc.id));
      }

      for (Session onlineSession in onlineSessions) {
        _sessions.removeWhere((session) => onlineSession.id == session.id);
      }

      _sessions.addAll(onlineSessions);

      logger.d("${onlineSessions.length} sessions added from cloud");
    }

    // to be on the save side converting all sessions to user (no public)
    _sessions = _sessions.map((session) => session.toUser()).toList();

    _sessions.sort((a, b) => b.date.compareTo(a.date));

    notifyListeners();
  }

  removeSessionFB(Session session) {
    logger.d("sessions ${session.id} remove from firebase START");
    if (session.id.isNotEmpty) {
      unawaited(userSessionsCollection
          .delete(session.id)
          .catchError((error) => logger.e("Delete failed: $error")));
      logger.d("sessions ${session.id} remove from firebase DONE");
    } else {
      logger.d("sessions ${session.id} remove from firebase NOT DONE");
    }
  }

  Future<void> addSessionsFB() async {
    for (Session session in _sessions) {
      addSessionFB(session);
    }
    await getSessionsFB();
  }

  /// Writes [session] to Firestore and adds it to the local list right away.
  /// The write itself is not awaited (it stays queued while offline), so a
  /// rejection by the server is reported through [onError] instead.
  /// The session as Firestore will store it: a round trip through the same
  /// toJsonFB/fromJsonFB that sync uses, so everything that isn't saved
  /// (deselected activities, workouts, exercises, boards, …) is dropped and
  /// the screen after saving matches a session loaded later.
  Session _asStored(Session session) {
    try {
      final json = session.toUser().toJsonFB(updateTimeStamp: false)
        ..remove(jsonLastModifiedFB); // DateTime isn't JSON-encodable
      final stored = Session.fromJsonFB(
          jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
          importID: session.id);
      stored.lastModified = session.lastModified;
      return stored;
    } catch (e) {
      logger.e("session ${session.id} local copy failed: $e");
      return session.copyWith();
    }
  }

  String addSessionFB(Session session,
      {void Function(Session session, Object error)? onError}) {
    logger.d("session ${session.id} add to firebase START");

    final isNew = session.id.isEmpty;
    if (isNew) session.id = userSessionsCollection.newId();

    unawaited(userSessionsCollection
        .set(session.id, session.toUser().toJsonFB(updateTimeStamp: true))
        .catchError((error, stack) {
      logger.e("Failed to sync session ${session.id}: $error");
      reportError(error, stack, reason: 'session save failed');
      // The server never got a new session, so drop the optimistic entry.
      // A failed update is rolled back by Firestore and arrives through
      // the snapshot listener.
      if (isNew) {
        _sessions.removeWhere((s) => s.id == session.id);
        notifyListeners();
      }
      onError?.call(session, error);
    }));
    logger.d("session ${session.id} add to firebase DONE");

    // Optimistically add to the local list so the caller can confirm the save
    // without waiting for the Firestore snapshot (which is delayed when the
    // query orders by FieldValue.serverTimestamp).
    final localSession = _asStored(session);
    final index = _sessions.indexWhere((s) => s.id == session.id);
    if (index != -1) {
      _sessions[index] = localSession;
    } else {
      _sessions.add(localSession);
    }
    _resetLocationGroups();

    return session.id;
  }

  /// Writes many sessions in a few batches (an import) and adds them to the
  /// list with one update, instead of one write, sort and redraw per session.
  Future<void> _addSessionsBatchFB(List<Session> sessions) async {
    if (sessions.isEmpty) return;
    final docs = <String, Map<String, dynamic>>{};
    for (final session in sessions) {
      if (session.id.isEmpty) session.id = userSessionsCollection.newId();
      docs[session.id] = session.toUser().toJsonFB(updateTimeStamp: true);
    }

    unawaited(userSessionsCollection.setAll(docs).catchError((error, stack) {
      logger.e("Failed to sync ${docs.length} imported sessions: $error");
      reportError(error, stack, reason: 'session import failed');
      _sessions.removeWhere((s) => docs.containsKey(s.id));
      notifyListeners();
    }));

    final known = {for (final s in _sessions) s.id};
    _sessions.addAll(sessions
        .where((s) => !known.contains(s.id))
        .map(_asStored));
    _sessions.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  List<String> activitiesList(int year) {
    List<String> allActivities = [];

    for (var session in _sessions) {
      if (year == 0 || session.date.year == year) {
        allActivities.addAll(session.activities.map((e) => e.name).toList());
      }
    }

    return allActivities;
  }

  List<String> workoutsList(int year) {
    List<String> allWorkouts = [];

    for (var session in _sessions) {
      if (year == 0 || session.date.year == year) {
        for (var activity in session.activities) {
          allWorkouts.addAll(activity.workouts.map((e) => e.name).toList());
        }
      }
    }

    return allWorkouts;
  }

  List<String> exercisesList(int year) {
    List<String> allExercises = [];

    for (var session in _sessions) {
      if (year == 0 || session.date.year == year) {
        for (var activity in session.activities) {
          for (var workout in activity.workouts) {
            allExercises.addAll(workout.exercises.map((e) => e.name).toList());
          }
        }
      }
    }

    return allExercises;
  }

  List<Activity> allActivities() {
    List<Activity> allActivities = [];

    for (var session in _sessions) {
      allActivities.addAll(session.activities.map((a) => a.copyWith()));
    }

    for (Activity activity in allActivities) {
      activity.previous = true;
      activity.sents = [];

      for (Field field in activity.fields) {
        field.previous = true;
      }

      for (Workout workout in activity.workouts) {
        workout.previous = true;
        for (Exercise exercise in workout.exercises) {
          exercise.previous = true;
          for (Field field in exercise.fields) {
            field.previous = true;
          }
        }
      }
      for (Board board in activity.boards) {
        board.previous = true;
        board.sents = [];
      }
    }

    return mergeActivities(allActivities);
  }

  List<Location> allLocations() {
    List<Location> allLocations = [];

    for (var session in _sessions) {
      allLocations.add(session.location.copyWith(previous: true));
    }
    return allLocations;
  }

  Map activeDaysPerMonth(int year,
      {String activity = "",
      String workout = "",
      String exercise = "",
      // a [locationKey]
      String location = ""}) {
    Map activeDaysWithMonth = {};
    Map activeDaysPerMonth = {};

    for (int i = 1; i < 13; i++) {
      activeDaysPerMonth[i] = 0;
    }

    for (var session in _sessions) {
      if (session.date.year == year) {
        if ((activity.isNotEmpty &&
                    session.activities
                        .any((element) => element.name == activity) ||
                activity.isEmpty) &&
            (workout.isNotEmpty &&
                    session.activities.any((element) => element.workouts
                        .any((element) => element.name == workout)) ||
                workout.isEmpty) &&
            (exercise.isNotEmpty &&
                    session.activities.any((element) => element.workouts.any(
                        (element) => element.exercises
                            .any((element) => element.name == exercise))) ||
                exercise.isEmpty) &&
            (location.isNotEmpty && locationKey(session.location) == location ||
                location.isEmpty)) {
          activeDaysWithMonth[session.date.day.toString().padLeft(2, "0") +
                  session.date.month.toString().padLeft(2, "0")] =
              session.date.month;
        }
      }
    }

    activeDaysWithMonth.forEach((key, value) {
      activeDaysPerMonth[value] = activeDaysPerMonth[value] + 1;
    });

    return activeDaysPerMonth;
  }

  Map activitiesTotalsPerYear(int year, {int amount = 0}) {
    Map activitiesTotal = {};

    activitiesTotal = activitiesList(year).fold({}, (map, element) {
      map[element] = (map[element] ?? 0) + 1;
      return map;
    });

    if (amount == 0) {
      return sortByValue(activitiesTotal);
    } else {
      return mapTake(sortByValue(activitiesTotal), amount);
    }
  }

  Map workoutsTotalsPerYear(int year, {int amount = 0}) {
    Map workoutsTotal = {};

    workoutsTotal = workoutsList(year).fold({}, (map, element) {
      map[element] = (map[element] ?? 0) + 1;
      return map;
    });

    if (amount == 0) {
      return sortByValue(workoutsTotal);
    } else {
      return mapTake(sortByValue(workoutsTotal), amount);
    }
  }

  Map exerciseTotalsPerYear(int year, {int amount = 0}) {
    Map exercisesTotal = {};

    exercisesTotal = exercisesList(year).fold({}, (map, element) {
      map[element] = (map[element] ?? 0) + 1;
      return map;
    });

    if (amount == 0) {
      return sortByValue(exercisesTotal);
    } else {
      return mapTake(sortByValue(exercisesTotal), amount);
    }
  }

  Set<String> exerciseNamesForWorkout(String workoutName, {int year = 0}) {
    final names = <String>{};
    for (final session in _sessions) {
      if (year != 0 && session.date.year != year) continue;
      for (final activity in session.activities) {
        for (final workout in activity.workouts) {
          if (workout.name == workoutName) {
            names.addAll(workout.exercises.map((e) => e.name));
          }
        }
      }
    }
    return names;
  }

  /// Sessions per place, keyed by [locationKey].
  Map locationsTotalsPerYear(int year, {int amount = 0}) {
    Map locationsTotal = {};

    List<String> allLocations = [];
    for (var session in _sessions) {
      if (year == 0 || session.date.year == year) {
        allLocations.add(locationKey(session.location));
      }
    }

    locationsTotal = allLocations.fold({}, (map, element) {
      map[element] = (map[element] ?? 0) + 1;
      return map;
    });

    if (amount == 0) {
      return sortByValue(locationsTotal);
    } else {
      return mapTake(sortByValue(locationsTotal), amount);
    }
  }

  List<int> allSessionYears() {
    final years = _sessions.map((s) => s.date.year).toSet().toList()..sort();
    return years;
  }

  Map activeDaysPerYear(
      {String activity = "",
      String workout = "",
      String exercise = "",
      // a [locationKey]
      String location = ""}) {
    Map<String, int> activeDayKeys = {};

    for (var session in _sessions) {
      if ((activity.isNotEmpty &&
                  session.activities.any((e) => e.name == activity) ||
              activity.isEmpty) &&
          (workout.isNotEmpty &&
                  session.activities
                      .any((e) => e.workouts.any((w) => w.name == workout)) ||
              workout.isEmpty) &&
          (exercise.isNotEmpty &&
                  session.activities.any((e) => e.workouts.any(
                      (w) => w.exercises.any((ex) => ex.name == exercise))) ||
              exercise.isEmpty) &&
          (location.isNotEmpty && locationKey(session.location) == location ||
              location.isEmpty)) {
        final key =
            '${session.date.year}-${session.date.month.toString().padLeft(2, "0")}-${session.date.day.toString().padLeft(2, "0")}';
        activeDayKeys[key] = session.date.year;
      }
    }

    Map result = {};
    activeDayKeys.forEach((key, year) {
      result[year] = (result[year] ?? 0) + 1;
    });
    final sorted = Map.fromEntries(
        result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
    return sorted;
  }

  Map durationPerYear() {
    Map result = {};
    for (var session in _sessions) {
      final y = session.date.year;
      result[y] = (result[y] ?? 0) + (session.duration ?? 0);
    }
    final sorted = Map.fromEntries(
        result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
    return sorted;
  }

  Map activityCountPerYear(String activityName) {
    Map result = {};
    for (var session in _sessions) {
      if (session.activities.any((a) => a.name == activityName)) {
        final y = session.date.year;
        result[y] = (result[y] ?? 0) + 1;
      }
    }
    final sorted = Map.fromEntries(
        result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
    return sorted;
  }

  Map workoutCountPerYear(String workoutName) {
    Map result = {};
    for (var session in _sessions) {
      if (session.activities
          .any((a) => a.workouts.any((w) => w.name == workoutName))) {
        final y = session.date.year;
        result[y] = (result[y] ?? 0) + 1;
      }
    }
    final sorted = Map.fromEntries(
        result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
    return sorted;
  }

  Map exerciseCountPerYear(String exerciseName) {
    Map result = {};
    for (var session in _sessions) {
      if (session.activities.any((a) => a.workouts
          .any((w) => w.exercises.any((e) => e.name == exerciseName)))) {
        final y = session.date.year;
        result[y] = (result[y] ?? 0) + 1;
      }
    }
    final sorted = Map.fromEntries(
        result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
    return sorted;
  }

  Map locationCountPerYear(String locationKey) {
    Map result = {};
    for (var session in _sessions) {
      if (this.locationKey(session.location) == locationKey) {
        final y = session.date.year;
        result[y] = (result[y] ?? 0) + 1;
      }
    }
    final sorted = Map.fromEntries(
        result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
    return sorted;
  }

  /// Chart value of [field]: numbers as they are, time fields in seconds.
  /// Null for fields that cannot be charted, like text or an empty time.
  double? _chartValue(Field field) {
    if (field.type == FieldType.Time) {
      final seconds = field.getValueSeconds();
      // 00:00:00 is a time that was not filled in
      return seconds == null || seconds == 0 ? null : seconds.toDouble();
    }
    return field.isValueNumber() ? field.getValueNumber() : null;
  }

  /// Fields are grouped by name and kind, so a name used for both numbers
  /// and times does not mix the two units in one line.
  void _addChartPoint(Map<ChartFieldKey, List<Map<int, double>>> fieldData,
      Field field, DateTime date) {
    final value = _chartValue(field);
    if (value == null) return;
    final key = (name: field.name, isTime: field.type == FieldType.Time);
    (fieldData[key] ??= []).add({date.microsecondsSinceEpoch: value});
  }

  Map<ChartFieldKey, List<Map<int, double>>> exerciseData(
      int statsYear, String name) {
    Map<ChartFieldKey, List<Map<int, double>>> fieldData = {};

    for (Session session in _sessions) {
      for (Activity activity in session.activities) {
        if (statsYear == 0 || session.date.year == statsYear) {
          for (var workout in activity.workouts) {
            workout.exercises
                .where((exercise) => exercise.name == name)
                .forEach((exercise) {
              for (var field in exercise.fields) {
                _addChartPoint(fieldData, field, session.date);
              }
            });
          }
        }
      }
    }

    return fieldData;
  }

  Map<ChartFieldKey, List<Map<int, double>>> activityFieldData(
      int statsYear, String name) {
    Map<ChartFieldKey, List<Map<int, double>>> fieldData = {};

    for (Session session in _sessions) {
      if (statsYear == 0 || session.date.year == statsYear) {
        for (Activity activity in session.activities) {
          if (activity.name == name) {
            for (var field in activity.fields) {
              _addChartPoint(fieldData, field, session.date);
            }
          }
        }
      }
    }

    return fieldData;
  }

  Map<String, int> durationPerDay(DateTime date) {
    Map<String, int> durations = {};

    int daysInMonth = DateUtils.getDaysInMonth(date.year, date.month);

    for (int i = 1; i <= daysInMonth; i++) {
      durations[i.toString()] = 0;
    }

    for (var session in _sessions) {
      if (session.date.year == date.year && session.date.month == date.month) {
        durations[session.date.day.toString()] =
            (durations[session.date.day.toString()] ?? 0) +
                (session.duration ?? 0).toInt();
      }
    }
    return durations;
  }

  Map durationPerMonth(int year) {
    Map durations = {};

    for (int i = 1; i < 13; i++) {
      durations[i] = 0;
    }

    for (var session in _sessions) {
      if (session.date.year == year) {
        durations[session.date.month] =
            durations[session.date.month] + (session.duration ?? 0);
      }
    }

    return durations;
  }

  Map exertionPerMonth(int year) {
    Map exertions = {};

    for (int i = 1; i < 13; i++) {
      exertions[i] = 0;
    }

    for (var session in _sessions) {
      if (session.date.year == year) {
        exertions[session.date.month] =
            exertions[session.date.month] + (session.exertionLevel ?? 0);
      }
    }

    return exertions;
  }

  /// Average exertion level per year across all sessions that recorded an
  /// exertion. Years without any rated session are omitted.
  Map exertionAveragePerYear() {
    Map<int, double> sums = {};
    Map<int, int> counts = {};
    for (var session in _sessions) {
      if (session.exertionLevel == null) continue;
      final y = session.date.year;
      sums[y] = (sums[y] ?? 0) + session.exertionLevel!;
      counts[y] = (counts[y] ?? 0) + 1;
    }
    Map<int, double> result = {};
    for (var y in sums.keys) {
      result[y] = sums[y]! / counts[y]!;
    }
    final sorted = Map.fromEntries(
        result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
    return sorted;
  }

  /// Average exertion level per month (1-12) for [year]. Months without any
  /// rated session are 0.
  Map exertionAveragePerMonth(int year) {
    Map<int, double> sums = {};
    Map<int, int> counts = {};
    for (int i = 1; i < 13; i++) {
      sums[i] = 0;
      counts[i] = 0;
    }
    for (var session in _sessions) {
      if (session.date.year == year && session.exertionLevel != null) {
        sums[session.date.month] =
            sums[session.date.month]! + session.exertionLevel!;
        counts[session.date.month] = counts[session.date.month]! + 1;
      }
    }
    Map<int, double> result = {};
    for (int i = 1; i < 13; i++) {
      result[i] = counts[i]! > 0 ? sums[i]! / counts[i]! : 0;
    }
    return result;
  }

  /// Average exertion level per day for the month of [date]. Days with more
  /// than one session are averaged; days without a rated session are 0.
  Map<String, double> exertionAveragePerDay(DateTime date) {
    int daysInMonth = DateUtils.getDaysInMonth(date.year, date.month);
    Map<String, double> sums = {};
    Map<String, int> counts = {};
    for (int i = 1; i <= daysInMonth; i++) {
      sums[i.toString()] = 0;
      counts[i.toString()] = 0;
    }
    for (var session in _sessions) {
      if (session.date.year == date.year &&
          session.date.month == date.month &&
          session.exertionLevel != null) {
        final d = session.date.day.toString();
        sums[d] = sums[d]! + session.exertionLevel!;
        counts[d] = counts[d]! + 1;
      }
    }
    Map<String, double> result = {};
    for (int i = 1; i <= daysInMonth; i++) {
      final d = i.toString();
      result[d] = counts[d]! > 0 ? sums[d]! / counts[d]! : 0;
    }
    return result;
  }

  bool dateHasActivity(DateTime currentDate) {
    for (Session session in _sessions) {
      if (session.date.year == currentDate.year &&
          session.date.month == currentDate.month &&
          session.date.day == currentDate.day) {
        return true;
      }
    }
    return false;
  }

  readFileToMemory({String filepath = ""}) async {
    if (filepath.isEmpty) filepath = await path(fileSessions);
    Map sessions = await read(filepath);

    logger.d("sessions read from file to memory");

    List<Session> sessionList = [];
    sessions.forEach((name, map) {
      if (map.runtimeType != String) {
        Map session = jsonDecode(jsonEncode(map));
        session[jsonID] = name;
        sessionList.add(Session.fromJsonFB(session as Map<String, dynamic>));
      }
    });

    logger.d("sessions loaded from file to memory: ${sessionList.length}");

    _sessions = sessionList;
    _resetLocationGroups();
  }

  /// Adds the sessions in an exported sessions file that are not stored yet
  /// (by id) and returns how many were added.
  Future<int> readFileToFB({String filepath = ""}) async {
    if (filepath.isEmpty) filepath = await path(fileSessions);
    Map sessions = await read(filepath);

    logger.d("read sessions from file to firebase START");

    List<Session> sessionList = [];
    sessions.forEach((id, map) {
      if (map.runtimeType != String) {
        Map<String, dynamic> session = jsonDecode(jsonEncode(map));
        sessionList.add(Session.fromJsonFB(session, importID: id));
      }
    });

    List<Session> toIngestSessions = [];

    for (Session session in sessionList) {
      if (!_sessions.any((searchSession) => searchSession.id == session.id)) {
        toIngestSessions.add(session);
      }
    }

    await _addSessionsBatchFB(toIngestSessions);

    logger.d("read sessions from file to firebase DONE");
    return toIngestSessions.length;
  }

  Future<void> writeToFile() async {
    Map temp = {};

    for (Session session in _sessions.reversed.toList()) {
      temp[session.id] = session.toJsonFB(updateTimeStamp: false);
      temp[session.id].remove(jsonLastModifiedFB);
    }

    await writeJson(temp, fileSessions);
  }

  deleteSessionsInMemory() {
    _sessions = [];
    _resetLocationGroups();
  }

  Future<void> updateUser(AppUser appUser) async {
    if (!dataLoading && appUser.loggedIn) {
      logger.d("sessions updateUser START");

      dataLoading = true;

      try {
        user = appUser;
        userSessionsCollection = backend
            .collection("$firebaseUsers/${appUser.uid}/$firebaseSessions");
        deleteSessionsInMemory();

        await _sessionsSubscription?.cancel();
        _sessionsSubscription = null;

        await getSessionsFB(cacheOnly: true);

        listenToSessions();
      } finally {
        dataLoading = false;
        notifyListeners();
      }

      logger.d("sessions updateUser DONE");
    }
  }

  void listenToSessions() {
    _sessionsSubscription?.cancel();

    _sessionsSubscription = userSessionsCollection
        .watch(orderBy: jsonLastModifiedFB, descending: true)
        .listen((changes) {
      // id -> position, so a large event (an import) costs one pass over the
      // list instead of one search per change
      final indexById = {
        for (var i = 0; i < _sessions.length; i++) _sessions[i].id: i
      };
      var removed = false;
      for (var change in changes) {
        final session =
            Session.fromJsonFB(change.doc.data, importID: change.doc.id)
                .toUser();

        switch (change.type) {
          case DocChangeType.added:
          case DocChangeType.modified:
            final index = indexById[session.id];
            if (index != null) {
              _sessions[index] = session;
            } else {
              indexById[session.id] = _sessions.length;
              _sessions.add(session);
            }
            break;
          case DocChangeType.removed:
            if (indexById.remove(session.id) != null) {
              _sessions.removeWhere((s) => s.id == session.id);
              removed = true;
            }
            break;
        }
        if (removed) {
          // positions after a removal are stale
          indexById
            ..clear()
            ..addAll({
              for (var i = 0; i < _sessions.length; i++) _sessions[i].id: i
            });
          removed = false;
        }
      }
      logger.d("${changes.length} session changes synced");
      _sessions.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
    }, onError: (error) {
      logger.e("User sessions stream error: $error");
    });
  }

  @override
  void dispose() {
    _sessionsSubscription?.cancel();
    _sessionsSubscription = null;
    super.dispose();
  }
}
