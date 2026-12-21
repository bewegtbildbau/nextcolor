import 'dart:convert';

import '../constants/constants_json.dart';

class Sent {
  String grade = "";
  String gradeSystem = "";
  String style = "";
  String name = "";

  Map notIngested = {};

  Sent(this.grade, this.gradeSystem, this.style);

  get hash {
    return name + grade + gradeSystem + style;
  }

  Sent.fromJson(Map map) {
    Map sent = jsonDecode(jsonEncode(map));
    if (sent.containsKey(jsonSentGrade)) {
      grade = sent[jsonSentGrade];
      sent.remove(jsonSentGrade);
    }
    if (sent.containsKey(jsonSentGradingSystem)) {
      gradeSystem = sent[jsonSentGradingSystem];
      sent.remove(jsonSentGradingSystem);
    }
    if (sent.containsKey(jsonSentStyle)) {
      style = sent[jsonSentStyle];
      sent.remove(jsonSentStyle);
    }
    if (sent.containsKey(jsonSentName)) {
      name = sent[jsonSentName].trim();
      sent.remove(jsonSentName);
    }
    notIngested = sent;
  }

  Map toJson() {
    Map returnMap = {};

    if (grade.isNotEmpty) returnMap[jsonSentGrade] = grade;
    if (gradeSystem.isNotEmpty) {
      returnMap[jsonSentGradingSystem] = gradeSystem;
    }
    if (style.isNotEmpty) returnMap[jsonSentStyle] = style;
    if (name.isNotEmpty) returnMap[jsonSentName] = name.trim();

    return returnMap;
  }

  Sent copyWith({
    String? grade,
    String? gradeSystem,
    String? style,
    String? name,
  }) {
    Sent newSent = Sent(
      grade ?? this.grade,
      gradeSystem ?? this.gradeSystem,
      style ?? this.style,
    );

    newSent.name = name ?? this.name;

    return newSent;
  }
}
