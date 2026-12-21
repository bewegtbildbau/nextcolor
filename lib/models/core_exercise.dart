import 'dart:convert';

import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_fieldobject.dart';

import 'package:nextcolor/constants/constants_json.dart';

class Exercise extends FieldObject {
  @override
  String name = "";
  bool isSelected = true; // multiple can be selected

  bool previous = false; // not to and from json
  bool public = false; // not to and from json

  Map notIngested = {};

  Exercise(this.name) {
    name = name.trim();
  }

  Exercise.fromJson(Map<dynamic, dynamic> map) {
    fields.clear();

    Map exercise = jsonDecode(jsonEncode(map));
    name = exercise[jsonExerciseName].trim();
    exercise.remove(jsonExerciseName);

    if (exercise.containsKey(jsonFields)) {
      for (var field in (exercise[jsonFields] as List<dynamic>)) {
        fields.add(Field.fromJson(field));
        if (fields.last.notIngested.isNotEmpty) {
          if (!notIngested.containsKey(jsonFields)) {
            notIngested[jsonFields] = [{}];
          }
          (notIngested[jsonFields] as List<Map>).add(fields.last.notIngested);
        }
      }
      exercise.remove(jsonFields);
    }
    notIngested.addAll(exercise);
  }

  Map toJson() {
    return {
      jsonExerciseName: name.trim(),
      if (fields.isNotEmpty)
        jsonFields: fields.map((field) => field.toJson()).toList(),
    };
  }

  Map toDraftJson() {
    return {
      ...toJson(),
      jsonDraftIsSelected: isSelected,
    };
  }

  Exercise.fromDraftJson(Map<dynamic, dynamic> map) {
    Map exercise = jsonDecode(jsonEncode(map));
    name = exercise[jsonExerciseName].trim();
    exercise.remove(jsonExerciseName);

    isSelected = exercise[jsonDraftIsSelected] as bool? ?? true;
    exercise.remove(jsonDraftIsSelected);

    if (exercise.containsKey(jsonFields)) {
      for (var field in (exercise[jsonFields] as List<dynamic>)) {
        fields.add(Field.fromJson(field));
        if (fields.last.notIngested.isNotEmpty) {
          if (!notIngested.containsKey(jsonFields)) {
            notIngested[jsonFields] = [{}];
          }
          (notIngested[jsonFields] as List<Map>).add(fields.last.notIngested);
        }
      }
      exercise.remove(jsonFields);
    }
    notIngested.addAll(exercise);
  }

  Exercise copyWith({
    String? name,
    bool? isSelected,
    bool? public,
    bool? previous,
    List<Field>? fields,
  }) {
    final newExercise = Exercise(name ?? this.name);

    newExercise.isSelected = isSelected ?? this.isSelected;
    newExercise.public = public ?? this.public;
    newExercise.previous = previous ?? this.previous;

    if (fields != null) {
      newExercise.fields = fields
          .map((field) => field.copyWith(previous: previous, public: public))
          .toList();
    } else {
      newExercise.fields = this
          .fields
          .map((field) => field.copyWith(previous: previous, public: public))
          .toList();
    }

    return newExercise;
  }

  Exercise toUser() {
    return copyWith(
      public: false,
    );
  }
}
