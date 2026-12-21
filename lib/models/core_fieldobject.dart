import 'dart:developer';

import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/models/core_field.dart';

/// Base class for anything that has fields.

abstract class FieldObject {
  List<Field> fields = <Field>[];

  String get name;

  Field getField(String name) {
    if (fields.where((field) => field.name == name).length > 1) {
      log('$runtimeType ${this.name} has multiple fields named $name');
    }
    if (fields.any((field) => field.name == name)) {
      return fields.firstWhere((field) => field.name == name);
    } else {
      return Field("", FieldType.values.first, "");
    }
  }

  void removeField(String name) {
    fields.removeWhere((field) => field.name == name);
  }

  bool fieldIsDuplicate(Field newField) {
    return fields.any((field) => field.name == newField.name);
  }

  // bool fieldIsDuplicate(Field field) {
  //   return fields.any((searchField) =>
  //   searchField.name == field.name &&
  //       searchField.public == field.public &&
  //       searchField.previous == field.previous);
  // }

  void addField(Field newField) {
    if (!fieldIsDuplicate(newField)) {
      fields.add(newField.copyWith());
    } else {
      log("field duplicate $name ${newField.name}");
    }
  }

  void changeField(String name, Field newField) {
    final index = fields.indexWhere((field) => field.name == name);
    if (index != -1) {
      fields[index] = newField.copyWith();
    }
  }
}
