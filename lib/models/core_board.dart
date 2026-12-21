import 'dart:convert';

import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_sent.dart';

class Board {
  String name = "";
  bool isSelected = true;
  bool public = false;
  bool previous = false;

  String gradingSystem = boulderingGradingSystems.first;
  List<Sent> sents = <Sent>[];

  // String lowestGrade = "";
  // String highestGrade = "";

  Map notIngested = {};

  Board(this.name);

  Board.fromJson(Map map) {
    Map board = jsonDecode(jsonEncode(map));
    if (board.containsKey(jsonBoardName)) {
      name = board[jsonBoardName];
      board.remove(jsonBoardName);
    }
    if (board.containsKey(jsonBoardGradingSystem)) {
      gradingSystem = board[jsonBoardGradingSystem];
      board.remove(jsonBoardGradingSystem);
    }
    // if (board.containsKey(jsonBoardLowestGrade)) {
    //   lowestGrade = board[jsonBoardLowestGrade];
    //   board.remove(jsonBoardLowestGrade);
    // }
    // if (board.containsKey(jsonBoardHighestGrade)) {
    //   highestGrade = board[jsonBoardHighestGrade];
    //   board.remove(jsonBoardHighestGrade);
    // }

    if (board.containsKey(jsonSents)) {
      for (var sent in (board[jsonSents] as List<dynamic>)) {
        sents.add(Sent.fromJson(sent));
      }
      board.remove(jsonSents);
    }

    notIngested = board;
  }

  Map toDraftJson() {
    return {
      ...toJson(),
      jsonDraftIsSelected: isSelected,
    };
  }

  Board.fromDraftJson(Map map) {
    Map board = jsonDecode(jsonEncode(map));
    if (board.containsKey(jsonBoardName)) {
      name = board[jsonBoardName];
      board.remove(jsonBoardName);
    }
    if (board.containsKey(jsonBoardGradingSystem)) {
      gradingSystem = board[jsonBoardGradingSystem];
      board.remove(jsonBoardGradingSystem);
    }
    if (board.containsKey(jsonSents)) {
      for (var sent in (board[jsonSents] as List<dynamic>)) {
        sents.add(Sent.fromJson(sent));
      }
      board.remove(jsonSents);
    }
    isSelected = board[jsonDraftIsSelected] as bool? ?? true;
    board.remove(jsonDraftIsSelected);
    notIngested = board;
  }

  Map toJson({bool saveAsPreset = false}) {
    Map returnMap = {};

    if (name.isNotEmpty) {
      returnMap[jsonBoardName] = name.trim();
    }

    if (gradingSystem.isNotEmpty) {
      returnMap[jsonBoardGradingSystem] = gradingSystem;
    }
    // if (lowestGrade.isNotEmpty) returnMap[jsonBoardLowestGrade] = lowestGrade;
    // if (highestGrade.isNotEmpty) {
    //   returnMap[jsonBoardHighestGrade] = highestGrade;
    // }

    if (!saveAsPreset) {
      List<Map> sentsMap = [];
      for (var sent in sents) {
        sentsMap.add(sent.toJson());
      }
      if (sentsMap.isNotEmpty) returnMap[jsonSents] = sentsMap;
    }

    return returnMap;
  }

  Board copyWith({
    String? name,
    bool? isSelected,
    bool? public,
    bool? previous,
    String? gradingSystem,
    List<Sent>? sents,
    // String? lowestGrade,
    // String? highestGrade,
  }) {
    Board newBoard = Board(name ?? this.name);
    newBoard.isSelected = isSelected ?? this.isSelected;
    newBoard.public = public ?? this.public;
    newBoard.previous = previous ?? this.previous;
    newBoard.gradingSystem = gradingSystem ?? this.gradingSystem;
    // newBoard.lowestGrade = lowestGrade ?? this.lowestGrade;
    // newBoard.highestGrade = highestGrade ?? this.highestGrade;

    if (sents != null) {
      newBoard.sents = sents.map((sent) => sent.copyWith()).toList();
    } else {
      newBoard.sents = this.sents.map((sent) => sent.copyWith()).toList();
    }

    return newBoard;
  }

  Board toUser() {
    return copyWith(public: false);
  }
}
