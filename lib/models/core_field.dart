import 'dart:convert';

import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';

class Field {
  String name = "";
  FieldType type = FieldType.Number; // number, time, text
  String value = "";

  bool previous = false; // not to and from json
  bool public = false; // not to and from json

  Map notIngested = {};

  Field(this.name, this.type, this.value) {
    name = name.trim();
  }

  Field.fromJson(Map<dynamic, dynamic> map) {
    Map field = jsonDecode(jsonEncode(map));
    if (field.containsKey(jsonFieldName)) {
      name = field[jsonFieldName].trim();
      field.remove(jsonFieldName);
    }
    if (field.containsKey(jsonFieldType)) {
      type = FieldType.values.byName(field[jsonFieldType]);
      field.remove(jsonFieldType);
    }
    if (field.containsKey(jsonFieldValue)) {
      value = field[jsonFieldValue];
      field.remove(jsonFieldValue);
    }
    notIngested = field;
  }

  Map toJson() {
    return {
      jsonFieldName: name.trim(),
      jsonFieldType: type.name,
      jsonFieldValue: value
    };
  }

  Field copyWith({
    String? name,
    FieldType? type,
    String? value,
    bool? public,
    bool? previous,
  }) {
    final newField = Field(
      name ?? this.name,
      type ?? this.type,
      value ?? this.value,
    );
    newField.public = public ?? this.public;
    newField.previous = previous ?? this.previous;

    return newField;
  }

  Field toUser() {
    return copyWith(
      public: false,
    );
  }

  bool isValueNumber() {
    return double.tryParse(value) != null;
  }

  double getValueNumber() {
    return double.parse(value);
  }

  bool isValueTime() {
    return DateTime.tryParse(value) != null;
  }

  DateTime getValueTime() {
    return DateTime.parse(value);
  }

  /// [input] as a time value "HH:MM:SS", or null if it is not a time.
  /// A plain number is seconds ("90" is 00:01:30), one colon is minutes and
  /// seconds ("5:30"), two colons are hours, minutes and seconds.
  static String? normalizeTime(String input) {
    final parts = input.trim().split(':');
    if (parts.length > 3 || parts.any((p) => p.isEmpty)) return null;
    final numbers = parts.map(int.tryParse).toList();
    if (numbers.contains(null)) return null;
    // only the first part may exceed its unit, as in "90" or "75:00"
    if (numbers.skip(1).any((n) => n! > 59)) return null;
    final seconds = numbers.fold<int>(0, (total, n) => total * 60 + n!);
    if (seconds > 99 * 3600 + 59 * 60 + 59) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    return "${two(seconds ~/ 3600)}:${two(seconds % 3600 ~/ 60)}:${two(seconds % 60)}";
  }

  /// Seconds of a time field's "H:MM:SS" value, or null if it is not one.
  int? getValueSeconds() {
    final parts = value.split(':');
    if (parts.length != 3) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final s = int.tryParse(parts[2]);
    if (h == null || m == null || s == null) return null;
    return h * 3600 + m * 60 + s;
  }
}
