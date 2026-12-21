import 'dart:convert';
import 'dart:developer';
import 'package:nextcolor/models/core_exercise.dart';

import '../constants/constants_json.dart';

class Workout {
  String name = "";
  bool public = false;
  bool previous = false;
  bool isSelected = true; // multiple can be selected
  List<Exercise> exercises = <Exercise>[];

  Map notIngested = {};

  Workout(this.name, {setPublic = false}) {
    public = setPublic;
    name = name.trim();
  }

  Workout.fromJson(Map<dynamic, dynamic> map, {importID = ""}) {
    Map workout = jsonDecode(jsonEncode(map));
    name = workout[jsonWorkoutName].trim();
    workout.remove(jsonWorkoutName);

    if (workout.containsKey(jsonPublic)) {
      public = workout[jsonPublic];
    }

    if (workout.containsKey(jsonExercises)) {
      for (Map exercise in (workout[jsonExercises] as List<dynamic>)) {
        exercises.add(Exercise.fromJson(exercise));
        if (exercises.last.notIngested.isNotEmpty) {
          if (!notIngested.containsKey(jsonExercises)) {
            notIngested[jsonExercises] = [{}];
          }
          (notIngested[jsonExercises] as List<Map>)
              .add(exercises.last.notIngested);
        }
      }
      workout.remove(jsonExercises);
    }
    notIngested.addAll(workout);
  }

  Map toJson({bool saveAsPreset = false}) {
    Map returnMap = {};

    List<Map> exercisesMap = [];

    for (var exercise in exercises) {
      if (exercise.isSelected || saveAsPreset) {
        exercisesMap.add(exercise.toJson());
      }
    }

    returnMap[jsonWorkoutName] = name;

    if (public) returnMap[jsonPublic] = public;

    if (exercisesMap.isNotEmpty) returnMap[jsonExercises] = exercisesMap;

    return returnMap;
  }

  Map toDraftJson() {
    final List<Map> exercisesMap =
        exercises.map((e) => e.toDraftJson()).toList();
    return {
      jsonWorkoutName: name,
      if (public) jsonPublic: public,
      if (exercisesMap.isNotEmpty) jsonExercises: exercisesMap,
      jsonDraftIsSelected: isSelected,
    };
  }

  Workout.fromDraftJson(Map<dynamic, dynamic> map) {
    Map workout = jsonDecode(jsonEncode(map));
    name = workout[jsonWorkoutName].trim();
    workout.remove(jsonWorkoutName);

    if (workout.containsKey(jsonPublic)) {
      public = workout[jsonPublic];
      workout.remove(jsonPublic);
    }

    isSelected = workout[jsonDraftIsSelected] as bool? ?? true;
    workout.remove(jsonDraftIsSelected);

    if (workout.containsKey(jsonExercises)) {
      for (Map exercise in (workout[jsonExercises] as List<dynamic>)) {
        exercises.add(Exercise.fromDraftJson(exercise));
        if (exercises.last.notIngested.isNotEmpty) {
          if (!notIngested.containsKey(jsonExercises)) {
            notIngested[jsonExercises] = [{}];
          }
          (notIngested[jsonExercises] as List<Map>)
              .add(exercises.last.notIngested);
        }
      }
      workout.remove(jsonExercises);
    }
    notIngested.addAll(workout);
  }

  Workout copyWith({
    String? name,
    bool? public,
    bool? previous,
    bool? isSelected,
    List<Exercise>? exercises,
  }) {
    final newWorkout = Workout(
      name ?? this.name,
      setPublic: public ?? this.public,
    );

    newWorkout.previous = previous ?? this.previous;

    newWorkout.isSelected = isSelected ?? this.isSelected;

    if (exercises != null) {
      newWorkout.exercises = exercises
          .map((exercise) =>
              exercise.copyWith(previous: previous, public: public))
          .toList();
    } else {
      newWorkout.exercises = this
          .exercises
          .map((exercise) =>
              exercise.copyWith(previous: previous, public: public))
          .toList();
    }

    return newWorkout;
  }

  Workout toUser() {
    return copyWith(public: false);
  }

  Exercise getExercise(String name) {
    if (exercises.where((exercise) => exercise.name == name).length > 1) {
      log("Workout ${this.name} has multiple exercises named $name");
    }
    if (exercises.any((exercise) => exercise.name == name)) {
      return exercises.firstWhere((exercise) => exercise.name == name);
    } else {
      return Exercise("");
    }
  }

  removeExercise(String name) {
    exercises.removeWhere((exercise) => exercise.name == name);
  }

  void addExercise(Exercise exercise) {
    if (!exerciseIsDuplicate(exercise)) {
      exercises.add(exercise.copyWith());
    }
  }

  bool exerciseIsDuplicate(Exercise newExercise) {
    return (exercises.any((exercise) => exercise.name == newExercise.name));
  }
}
