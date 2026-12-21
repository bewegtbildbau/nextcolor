import 'dart:developer';

import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_fieldobject.dart';
import 'package:nextcolor/models/core_sent.dart';
import 'package:nextcolor/models/core_workout.dart';

import 'package:nextcolor/constants/constants_json.dart';

class FlaggedActivity {
  final Activity activity;
  final List<Map<String, dynamic>> flags;

  FlaggedActivity(this.activity, this.flags);

  int get flagCount => flags.length;
}

class Activity extends FieldObject {
  @override
  String name = "";
  String id = ""; // through firebase and only used for FB saving
  bool public = false;
  bool pending = false;
  bool previous = false;
  bool isSelected = true; // multiple can be selected
  List<Workout> workouts = <Workout>[];
  List<int> gymGradingFlashes = []; // for color climbing
  List<int> gymGradingSents = []; // for color climbing
  List<int> gymGradingAttempts = []; // for color climbing
  List<int> gymSpecialsFlashes = [];
  List<int> gymSpecialsSents = [];
  List<int> gymSpecialsAttempts = [];
  List<Board> boards = <Board>[];
  List<Sent> sents = <Sent>[];

  DateTime lastModified = DateTime.fromMillisecondsSinceEpoch(0);

  Map notIngested = {};

  Activity(this.name, {setPublic = false}) {
    public = setPublic;
    name = name.trim();
  }

  Map<String, dynamic> toJsonFB(
      {bool saveAsPreset = false, required bool updateTimeStamp}) {
    // saveAsPreset
    //   saving
    //     for a session only is Selected gets saved
    //     for a preset all get saved

    Map<String, dynamic> returnMap = {};

    returnMap[jsonActivityName] = name.trim();

    List<Map> workoutsMap = [];
    for (var workout in workouts) {
      if (workout.isSelected || saveAsPreset) {
        workoutsMap.add(workout.toJson(saveAsPreset: saveAsPreset));
      }
    }

    if (workoutsMap.isNotEmpty) returnMap[jsonWorkouts] = workoutsMap;

    if (fields.isNotEmpty) {
      returnMap[jsonFields] = fields.map((field) => field.toJson()).toList();
    }

    if (!saveAsPreset) {
      if (gymGradingFlashes.isNotEmpty) {
        returnMap[jsonGymGradingFlashes] = gymGradingFlashes;
      }
      if (gymGradingSents.isNotEmpty) {
        returnMap[jsonGymGradingSents] = gymGradingSents;
      }
      if (gymGradingAttempts.isNotEmpty) {
        returnMap[jsonGymGradingAttempts] = gymGradingAttempts;
      }
      if (gymSpecialsFlashes.isNotEmpty) {
        returnMap[jsonGymSpecialsFlashes] = gymSpecialsFlashes;
      }
      if (gymSpecialsSents.isNotEmpty) {
        returnMap[jsonGymSpecialsSents] = gymSpecialsSents;
      }
      if (gymSpecialsAttempts.isNotEmpty) {
        returnMap[jsonGymSpecialsAttempts] = gymSpecialsAttempts;
      }
      List<Map> boardsMap = [];
      for (Board board in boards) {
        if (board.isSelected) {
          boardsMap.add(board.toJson());
        }
      }
      if (boardsMap.isNotEmpty) {
        returnMap[jsonBoards] = boardsMap;
      }

      List<Map> sentsMap = [];
      for (var sent in sents) {
        sentsMap.add(sent.toJson());
      }
      if (sentsMap.isNotEmpty) returnMap[jsonSents] = sentsMap;
    }

    if (saveAsPreset) {
      List<Map> boardsMap = [];
      for (var board in boards) {
        boardsMap.add(board.toJson(saveAsPreset: saveAsPreset));
      }
      if (boardsMap.isNotEmpty) returnMap[jsonBoards] = boardsMap;

      if (updateTimeStamp) {
        returnMap[jsonLastModifiedFB] =
            DateTime.now(); // FieldValue.serverTimestamp();
      } else {
        returnMap[jsonLastModifiedFB] = lastModified;
      }
    }

    return returnMap;
  }

  Activity.fromJsonFB(Map<dynamic, dynamic> activity, {String importID = ""}) {
    if (activity.containsKey(jsonLastModifiedFB)) {
      if (activity[jsonLastModifiedFB] != null) {
        lastModified = parseDateTime(activity[jsonLastModifiedFB]);
        activity.remove(jsonLastModifiedFB);
      }
    }

    if (activity.containsKey(jsonID)) {
      id = activity[jsonID];
    }

    if (importID.isNotEmpty) {
      id = importID;
    }

    name = activity[jsonActivityName];
    activity.remove(jsonActivityName);

    if (activity.containsKey(jsonWorkouts)) {
      for (Map workout in (activity[jsonWorkouts] as List<dynamic>)) {
        addWorkout(Workout.fromJson(workout));
        if (workouts.last.notIngested.isNotEmpty) {
          if (!notIngested.containsKey(jsonWorkouts)) {
            notIngested[jsonWorkouts] = [{}];
          }
          (notIngested[jsonWorkouts] as List<Map>)
              .add(workouts.last.notIngested);
        }
      }
      activity.remove(jsonWorkouts);
    }
    if (activity.containsKey(jsonFields)) {
      for (var field in (activity[jsonFields] as List<dynamic>)) {
        fields.add(Field.fromJson(field));
      }
      activity.remove(jsonFields);
    }
    if (activity.containsKey(jsonColorFlashesForConversion)) {
      gymGradingFlashes =
          (activity[jsonColorFlashesForConversion] as List<dynamic>)
              .map((e) => e as int)
              .toList();
      activity.remove(jsonColorFlashesForConversion);
    }
    if (activity.containsKey(jsonColorSentsForConversion)) {
      gymGradingSents = (activity[jsonColorSentsForConversion] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity.remove(jsonColorSentsForConversion);
    }
    if (activity.containsKey(jsonColorAttemptsForConversion)) {
      gymGradingAttempts =
          (activity[jsonColorAttemptsForConversion] as List<dynamic>)
              .map((e) => e as int)
              .toList();
      activity.remove(jsonColorAttemptsForConversion);
    }
    if (activity.containsKey(jsonGymGradingFlashes)) {
      gymGradingFlashes = (activity[jsonGymGradingFlashes] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity.remove(jsonGymGradingFlashes);
    }
    if (activity.containsKey(jsonGymGradingSents)) {
      gymGradingSents = (activity[jsonGymGradingSents] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity.remove(jsonGymGradingSents);
    }
    if (activity.containsKey(jsonGymGradingAttempts)) {
      gymGradingAttempts = (activity[jsonGymGradingAttempts] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity.remove(jsonGymGradingAttempts);
    }
    if (activity.containsKey(jsonGymSpecialsFlashes)) {
      gymSpecialsFlashes = (activity[jsonGymSpecialsFlashes] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity.remove(jsonGymSpecialsFlashes);
    }
    if (activity.containsKey(jsonGymSpecialsSents)) {
      gymSpecialsSents = (activity[jsonGymSpecialsSents] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity.remove(jsonGymSpecialsSents);
    }
    if (activity.containsKey(jsonGymSpecialsAttempts)) {
      gymSpecialsAttempts = (activity[jsonGymSpecialsAttempts] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity.remove(jsonGymSpecialsAttempts);
    }

    if (activity.containsKey(jsonBoards)) {
      for (Map board in (activity[jsonBoards] as List<dynamic>)) {
        addBoard(Board.fromJson(board));
        if (boards.last.notIngested.isNotEmpty) {
          if (!notIngested.containsKey(jsonBoards)) {
            notIngested[jsonBoards] = [{}];
          }
          (notIngested[jsonBoards] as List<Map>).add(boards.last.notIngested);
        }
      }
      activity.remove(jsonBoards);
    }

    // old board thingy > only one board and it had sents in activity
    if (activity.containsKey(jsonSelectedBoard)) {
      // workaround as not clear if string or map saved
      if (activity[jsonSelectedBoard].runtimeType == String) {
        boards.add(Board(activity[jsonSelectedBoard]));
      } else {
        boards.add(Board.fromJson(activity[jsonSelectedBoard]));
      }
    }

    if (activity.containsKey(jsonSents)) {
      // why even check like this ... if it is saved it should be displayed
      if (name == jsonActivityTypeClimbing ||
          name == jsonActivityTypeTrainingBoard ||
          name == jsonActivityTypeBouldering) {
        if (activity.containsKey(jsonSelectedBoard)) {
          for (var sent in (activity[jsonSents] as List<dynamic>)) {
            boards.last.sents.add(Sent.fromJson(sent));
          }
        } else {
          for (var sent in (activity[jsonSents] as List<dynamic>)) {
            sents.add(Sent.fromJson(sent));
          }
        }
      }

      activity.remove(jsonSents);
    }

    notIngested.addAll(activity);
  }

  Map<String, dynamic> toDraftJson() {
    Map<String, dynamic> returnMap = {};
    returnMap[jsonActivityName] = name.trim();
    returnMap[jsonDraftIsSelected] = isSelected;

    final List<Map> workoutsMap = workouts.map((w) => w.toDraftJson()).toList();
    if (workoutsMap.isNotEmpty) returnMap[jsonWorkouts] = workoutsMap;

    if (fields.isNotEmpty) {
      returnMap[jsonFields] = fields.map((field) => field.toJson()).toList();
    }

    if (gymGradingFlashes.isNotEmpty) {
      returnMap[jsonGymGradingFlashes] = gymGradingFlashes;
    }
    if (gymGradingSents.isNotEmpty) {
      returnMap[jsonGymGradingSents] = gymGradingSents;
    }
    if (gymGradingAttempts.isNotEmpty) {
      returnMap[jsonGymGradingAttempts] = gymGradingAttempts;
    }
    if (gymSpecialsFlashes.isNotEmpty) {
      returnMap[jsonGymSpecialsFlashes] = gymSpecialsFlashes;
    }
    if (gymSpecialsSents.isNotEmpty) {
      returnMap[jsonGymSpecialsSents] = gymSpecialsSents;
    }
    if (gymSpecialsAttempts.isNotEmpty) {
      returnMap[jsonGymSpecialsAttempts] = gymSpecialsAttempts;
    }

    final List<Map> boardsMap = boards.map((b) => b.toDraftJson()).toList();
    if (boardsMap.isNotEmpty) returnMap[jsonBoards] = boardsMap;

    final List<Map> sentsMap = sents.map((s) => s.toJson()).toList();
    if (sentsMap.isNotEmpty) returnMap[jsonSents] = sentsMap;

    return returnMap;
  }

  Activity.fromDraftJson(Map<dynamic, dynamic> activity) {
    name = activity[jsonActivityName];
    activity = Map.from(activity)..remove(jsonActivityName);

    isSelected = activity[jsonDraftIsSelected] as bool? ?? true;
    activity = Map.from(activity)..remove(jsonDraftIsSelected);

    if (activity.containsKey(jsonWorkouts)) {
      for (Map workout in (activity[jsonWorkouts] as List<dynamic>)) {
        addWorkout(Workout.fromDraftJson(workout));
        if (workouts.last.notIngested.isNotEmpty) {
          if (!notIngested.containsKey(jsonWorkouts)) {
            notIngested[jsonWorkouts] = [{}];
          }
          (notIngested[jsonWorkouts] as List<Map>)
              .add(workouts.last.notIngested);
        }
      }
      activity = Map.from(activity)..remove(jsonWorkouts);
    }

    if (activity.containsKey(jsonFields)) {
      for (var field in (activity[jsonFields] as List<dynamic>)) {
        fields.add(Field.fromJson(field));
      }
      activity = Map.from(activity)..remove(jsonFields);
    }

    if (activity.containsKey(jsonGymGradingFlashes)) {
      gymGradingFlashes = (activity[jsonGymGradingFlashes] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity = Map.from(activity)..remove(jsonGymGradingFlashes);
    }
    if (activity.containsKey(jsonGymGradingSents)) {
      gymGradingSents = (activity[jsonGymGradingSents] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity = Map.from(activity)..remove(jsonGymGradingSents);
    }
    if (activity.containsKey(jsonGymGradingAttempts)) {
      gymGradingAttempts = (activity[jsonGymGradingAttempts] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity = Map.from(activity)..remove(jsonGymGradingAttempts);
    }
    if (activity.containsKey(jsonGymSpecialsFlashes)) {
      gymSpecialsFlashes = (activity[jsonGymSpecialsFlashes] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity = Map.from(activity)..remove(jsonGymSpecialsFlashes);
    }
    if (activity.containsKey(jsonGymSpecialsSents)) {
      gymSpecialsSents = (activity[jsonGymSpecialsSents] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity = Map.from(activity)..remove(jsonGymSpecialsSents);
    }
    if (activity.containsKey(jsonGymSpecialsAttempts)) {
      gymSpecialsAttempts = (activity[jsonGymSpecialsAttempts] as List<dynamic>)
          .map((e) => e as int)
          .toList();
      activity = Map.from(activity)..remove(jsonGymSpecialsAttempts);
    }

    if (activity.containsKey(jsonBoards)) {
      for (Map board in (activity[jsonBoards] as List<dynamic>)) {
        addBoard(Board.fromDraftJson(board));
        if (boards.last.notIngested.isNotEmpty) {
          if (!notIngested.containsKey(jsonBoards)) {
            notIngested[jsonBoards] = [{}];
          }
          (notIngested[jsonBoards] as List<Map>).add(boards.last.notIngested);
        }
      }
      activity = Map.from(activity)..remove(jsonBoards);
    }

    if (activity.containsKey(jsonSents)) {
      for (var sent in (activity[jsonSents] as List<dynamic>)) {
        sents.add(Sent.fromJson(sent));
      }
      activity = Map.from(activity)..remove(jsonSents);
    }

    notIngested.addAll(activity);
  }

  Activity copyWith({
    String? name,
    String? id,
    bool? public,
    bool? pending,
    bool? previous,
    bool? isSelected,
    List<Workout>? workouts,
    List<int>? gymGradingFlashes,
    List<int>? gymGradingSents,
    List<int>? gymGradingAttempts,
    List<int>? gymSpecialsFlashes,
    List<int>? gymSpecialsSents,
    List<int>? gymSpecialsAttempts,
    List<Board>? boards,
    // Board? selectedBoard,
    List<Sent>? sents,
    List<Field>? fields,
    DateTime? lastModified,
  }) {
    final newActivity = Activity(
      name ?? this.name,
      setPublic: public ?? this.public,
    );

    newActivity.id = id ?? this.id;
    newActivity.pending = pending ?? this.pending;
    newActivity.previous = previous ?? this.previous;
    newActivity.isSelected = isSelected ?? this.isSelected;
    newActivity.lastModified = lastModified ?? this.lastModified;

    if (workouts != null) {
      newActivity.addWorkouts(workouts
          .map(
              (workout) => workout.copyWith(previous: previous, public: public))
          .toList());
    } else {
      newActivity.addWorkouts(this
          .workouts
          .map(
              (workout) => workout.copyWith(previous: previous, public: public))
          .toList());
    }

    newActivity.gymGradingFlashes =
        List<int>.from(gymGradingFlashes ?? this.gymGradingFlashes);
    newActivity.gymGradingSents =
        List<int>.from(gymGradingSents ?? this.gymGradingSents);
    newActivity.gymGradingAttempts =
        List<int>.from(gymGradingAttempts ?? this.gymGradingAttempts);
    newActivity.gymSpecialsFlashes =
        List<int>.from(gymSpecialsFlashes ?? this.gymSpecialsFlashes);
    newActivity.gymSpecialsSents =
        List<int>.from(gymSpecialsSents ?? this.gymSpecialsSents);
    newActivity.gymSpecialsAttempts =
        List<int>.from(gymSpecialsAttempts ?? this.gymSpecialsAttempts);

    if (boards != null) {
      newActivity.boards = boards.map((board) => board.copyWith()).toList();
    } else {
      newActivity.boards =
          this.boards.map((board) => board.copyWith()).toList();
    }

    if (fields != null) {
      newActivity.fields = fields
          .map((field) => field.copyWith(previous: previous, public: public))
          .toList();
    } else {
      newActivity.fields = this
          .fields
          .map((field) => field.copyWith(previous: previous, public: public))
          .toList();
    }
    // if (selectedBoard != null) {
    //   newActivity.selectedBoard = selectedBoard.copyWith();
    // } else {
    //   newActivity.selectedBoard = this.selectedBoard.copyWith();
    // }

    if (sents != null) {
      newActivity.sents = sents.map((sent) => sent.copyWith()).toList();
    } else {
      newActivity.sents = this.sents.map((sent) => sent.copyWith()).toList();
    }

    return newActivity;
  }

  Activity toUser() {
    return copyWith(
        public: false,
        workouts: workouts.map((workout) => workout.toUser()).toList(),
        boards: boards.map((board) => board.toUser()).toList(),
        fields: fields.map((field) => field.toUser()).toList());
  }

  List<String> getWorkoutNames() {
    return workouts.map((workout) => workout.name).toList();
  }

  Workout getWorkout(String name, bool public) {
    if (workouts.where((workout) => workout.name == name).length > 1) {
      log('Activity ${this.name} has multiple workouts named $name');
    }
    if (workouts.any((workout) => workout.name == name)) {
      return workouts.firstWhere((workout) => workout.name == name);
    } else {
      return Workout("");
    }
  }

  removeWorkout(String name, bool public) {
    workouts.removeWhere(
        (workout) => workout.name == name && workout.public == public);
  }

  bool workoutIsDuplicate(Workout workout) {
    return workouts.any((searchWorkout) =>
        searchWorkout.name == workout.name &&
        searchWorkout.public == workout.public &&
        searchWorkout.previous == workout.previous);
  }

  bool workoutIsNameDuplicate(Workout workout) {
    return workouts.any((searchWorkout) => searchWorkout.name == workout.name);
  }

  void addWorkout(Workout newWorkout) {
    if (!workoutIsDuplicate(newWorkout)) {
      workouts.add(newWorkout.copyWith());
    } else {
      log("workout duplicate $name ${newWorkout.name}");
    }
  }

  void addWorkouts(List<Workout> newWorkouts) {
    for (Workout workout in newWorkouts) {
      addWorkout(workout);
    }
  }

  Board getBoard(String name, bool public) {
    if (boards.where((board) => board.name == name).length > 1) {
      log('Activity ${this.name} has multiple boards named $name');
    }
    if (boards.any((board) => board.name == name)) {
      return boards.firstWhere((board) => board.name == name);
    } else {
      return Board("");
    }
  }

  addBoard(Board newBoard) {
    if (!boards.any((board) =>
        board.name == newBoard.name && board.public == newBoard.public)) {
      boards.add(newBoard);
    }
  }

  removeBoard(String name, bool public) {
    boards.removeWhere((board) => board.name == name && board.public == public);
  }

  void sortWorkouts() {
    workouts.sort(
        (a, b) => (a.name.toLowerCase()).compareTo((b.name.toLowerCase())));
  }

  void changeWorkout(Workout workout) {
    if (workouts
            .where((searchWorkout) => searchWorkout.name == workout.name)
            .length >
        1) {
      log('Activity $name has multiple workouts named $name');
    }
    if (workouts.any((searchWorkout) => searchWorkout.name == workout.name)) {
      int index = workouts.indexOf(workouts
          .firstWhere((searchWorkout) => searchWorkout.name == workout.name));
      if (index != -1) {
        workouts[index] = workout;
      }
    }
  }

  void setPublic(bool public) {
    this.public = public;
    for (Field field in fields) {
      field.public = this.public;
    }
    for (Workout workout in workouts) {
      workout.public = this.public;
      for (Exercise exercise in workout.exercises) {
        exercise.public = this.public;
        for (Field field in exercise.fields) {
          field.public = this.public;
        }
      }
    }
    for (Board board in boards) {
      board.public = this.public;
    }
  }

  bool boardIsDuplicate(Board user) {
    return boards.any((searchBoard) => searchBoard.name == user.name);
  }

  bool gymGradingEmpty() {
    return gymGradingFlashes.fold(0, (sumSents, item) => sumSents + item) ==
            0 &&
        gymGradingSents.fold(0, (sumSents, item) => sumSents + item) == 0 &&
        gymGradingAttempts.fold(0, (sumSents, item) => sumSents + item) == 0 &&
        gymSpecialsFlashes.fold(0, (sumSents, item) => sumSents + item) == 0 &&
        gymSpecialsSents.fold(0, (sumSents, item) => sumSents + item) == 0 &&
        gymSpecialsAttempts.fold(0, (sumSents, item) => sumSents + item) == 0;
  }

  void fillGymGrading(int length) {
    gymGradingFlashes = List.filled(length, 0);
    gymGradingSents = List.filled(length, 0);
    gymGradingAttempts = List.filled(length, 0);
  }

  void fillGymSpecials(int length) {
    gymSpecialsFlashes = List.filled(length, 0);
    gymSpecialsSents = List.filled(length, 0);
    gymSpecialsAttempts = List.filled(length, 0);
  }
}
