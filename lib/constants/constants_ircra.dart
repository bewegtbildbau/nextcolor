/// Converts a climbing or bouldering grade to the IRCRA reporting scale (1–33).
/// Returns null if the grade cannot be converted.
int? convertToIRCRA(String grade, String gradingSystem) {
  switch (gradingSystem) {
    case "Fontainebleau":
      return _fontToIRCRA[grade];
    case "Hueco":
      return _huecoToIRCRA[grade];
    case "French":
      return _frenchToIRCRA[grade];
    case "YDS":
      return _ydsToIRCRA[grade];
    case "UIAA":
      return _uiaaToIRCRA[grade];
    case "Ewbank":
      return _ewbankToIRCRA[grade];
    case "British Tech":
      return _britishTechToIRCRA[grade];
    case "Brazilian":
      return _brazilianToIRCRA[grade];
    case "Saxon":
      return _saxonToIRCRA[grade];
    default:
      return null;
  }
}

/// Converts an IRCRA value to a grade in the target system.
/// When no exact match exists, returns the nearest available grade.
/// Returns the IRCRA number as a string when targetSystem is "IRCRA".
/// Returns null for unknown systems.
String? convertFromIRCRA(int ircra, String targetSystem) {
  if (targetSystem == "IRCRA") return ircra.toString();
  final Map<int, String>? reverseMap = _getReverseMap(targetSystem);
  if (reverseMap == null || reverseMap.isEmpty) return null;
  if (reverseMap.containsKey(ircra)) return reverseMap[ircra];
  // Find nearest available grade key
  final List<int> keys = reverseMap.keys.toList()..sort();
  int nearest = keys.first;
  int minDiff = (ircra - keys.first).abs();
  for (final int key in keys) {
    final int diff = (ircra - key).abs();
    // Prefer lower grade when equidistant
    if (diff < minDiff || (diff == minDiff && key < nearest)) {
      minDiff = diff;
      nearest = key;
    }
  }
  return reverseMap[nearest];
}

/// Converts a grade from one system to another, pivoting through IRCRA.
/// Returns null when conversion is not possible.
String? convertGrade(String grade, String fromSystem, String toSystem) {
  if (fromSystem == toSystem) return grade;
  if (fromSystem == "IRCRA") {
    final int? ircra = int.tryParse(grade);
    if (ircra == null) return null;
    return convertFromIRCRA(ircra, toSystem);
  }
  final int? ircra = convertToIRCRA(grade, fromSystem);
  if (ircra == null) return null;
  return convertFromIRCRA(ircra, toSystem);
}

/// Returns the direct (no approximation) grade for a given IRCRA level.
/// Returns null when the system has no grade at that exact IRCRA level.
String? directGradeForIrcra(int ircra, String system) {
  if (system == "IRCRA") return ircra.toString();
  return _getReverseMap(system)?[ircra];
}

/// Returns all grades associated with this IRCRA value in the given system,
/// combining the reverse map (primary grade) and forward map (any additional
/// grades that canonically map to this IRCRA level). No duplicates.
/// Returns an empty list only when this IRCRA level is out of range for the system.
List<String> allDirectGradesForIrcra(int ircra, String system) {
  if (system == "IRCRA") return [ircra.toString()];
  final result = <String>[];
  // Reverse map gives the primary grade for this IRCRA (may be pre-baked nearest).
  final reverseGrade = _getReverseMap(system)?[ircra];
  if (reverseGrade != null) result.add(reverseGrade);
  // Forward map may have additional grades that canonically map to this IRCRA.
  final forwardMap = _getForwardMap(system);
  if (forwardMap != null) {
    for (final entry in forwardMap.entries) {
      if (entry.value == ircra && !result.contains(entry.key)) {
        result.add(entry.key);
      }
    }
  }
  // Sort by position in the forward map (insertion order = ascending difficulty).
  if (result.length > 1 && forwardMap != null) {
    final keys = forwardMap.keys.toList();
    result.sort((a, b) {
      final ai = keys.indexOf(a);
      final bi = keys.indexOf(b);
      if (ai == -1 && bi == -1) return a.compareTo(b);
      if (ai == -1) return 1;
      if (bi == -1) return -1;
      return ai.compareTo(bi);
    });
  }
  return result;
}

Map<String, int>? _getForwardMap(String system) {
  switch (system) {
    case "Fontainebleau":
      return _fontToIRCRA;
    case "Hueco":
      return _huecoToIRCRA;
    case "French":
      return _frenchToIRCRA;
    case "YDS":
      return _ydsToIRCRA;
    case "UIAA":
      return _uiaaToIRCRA;
    case "Ewbank":
      return _ewbankToIRCRA;
    case "British Tech":
      return _britishTechToIRCRA;
    case "Brazilian":
      return _brazilianToIRCRA;
    case "Saxon":
      return _saxonToIRCRA;
    default:
      return null;
  }
}

Map<int, String>? _getReverseMap(String system) {
  switch (system) {
    case "Fontainebleau":
      return _ircraToFont;
    case "Hueco":
      return _ircraToHueco;
    case "French":
      return _ircraToFrench;
    case "YDS":
      return _ircraToYds;
    case "UIAA":
      return _ircraToUiaa;
    case "Ewbank":
      return _ircraToEwbank;
    case "British Tech":
      return _ircraToBritishTech;
    case "Brazilian":
      return _ircraToBrazilian;
    case "Saxon":
      return _ircraToSaxon;
    default:
      return null;
  }
}

// ---------------------------------------------------------------------------
// Reverse maps: IRCRA → grade string.
// When multiple grades share an IRCRA level, the lower-difficulty grade wins.
// IRCRA levels with no grade in the system are simply absent (handled by
// convertFromIRCRA with nearest-grade fallback).
// ---------------------------------------------------------------------------

// Fontainebleau: covers IRCRA 9–33, gaps at 10, 11, 16, 22, 28
const Map<int, String> _ircraToFont = {
  7: "3",
  8: "4A",
  9: "4B",
  10: "4C",
  11: "4C",
  12: "5A",
  13: "5B",
  14: "5C",
  15: "5C",
  16: "6A",
  17: "6A+",
  18: "6B",
  19: "6C",
  20: "7A",
  21: "7A+",
  22: "7B",
  23: "7B+",
  24: "7C",
  25: "7C+",
  26: "8A",
  27: "8A+",
  28: "8B",
  29: "8B+",
  30: "8C",
  31: "8C+",
  32: "9A",
  33: "9A+",
};

// Hueco: covers IRCRA 9–33, gaps at 10, 16, 22, 28
const Map<int, String> _ircraToHueco = {
  7: "VB",
  8: "V0-",
  9: "V0",
  10: "V0+",
  11: "V0+",
  12: "V1",
  13: "V1",
  14: "V2",
  15: "V2",
  16: "V3",
  17: "V3",
  18: "V4",
  19: "V5",
  20: "V6",
  21: "V7",
  22: "V8",
  23: "V8",
  24: "V9",
  25: "V10",
  26: "V11",
  27: "V12",
  28: "V13",
  29: "V14",
  30: "V15",
  31: "V16",
  32: "V17",
  33: "V18",
};

// French: covers IRCRA 1–33, gap at 16
const Map<int, String> _ircraToFrench = {
  1: "2",
  2: "2",
  3: "3b",
  4: "4a",
  5: "4b",
  6: "4c",
  7: "5a",
  8: "5b",
  9: "5c",
  10: "6a",
  11: "6a+",
  12: "6b",
  13: "6b+",
  14: "6c",
  15: "6c+",
  16: "6c+",
  17: "7a",
  18: "7a+",
  19: "7b",
  20: "7b+",
  21: "7c",
  22: "7c+",
  23: "8a",
  24: "8a+",
  25: "8b",
  26: "8b+",
  27: "8c",
  28: "8c+",
  29: "9a",
  30: "9a+",
  31: "9b",
  32: "9b+",
  33: "9c",
};

// YDS: covers IRCRA 1–33, no gaps
const Map<int, String> _ircraToYds = {
  1: "5.1",
  2: "5.2",
  3: "5.3",
  4: "5.4",
  5: "5.5",
  6: "5.6",
  7: "5.7",
  8: "5.8",
  9: "5.9",
  10: "5.10a",
  11: "5.10b",
  12: "5.10c",
  13: "5.10d",
  14: "5.11a",
  15: "5.11b",
  16: "5.11c",
  17: "5.11d",
  18: "5.12a",
  19: "5.12b",
  20: "5.12c",
  21: "5.12d",
  22: "5.13a",
  23: "5.13b",
  24: "5.13c",
  25: "5.13d",
  26: "5.14a",
  27: "5.14b",
  28: "5.14c",
  29: "5.14d",
  30: "5.15a",
  31: "5.15b",
  32: "5.15c",
  33: "5.15d",
};

// UIAA: covers IRCRA 1–32 + 33, gaps at 2, 14, 16, 19, 24, 30
// I and II both map to IRCRA 1; I wins. III+/IV-/IV all map to 4; III+ wins.
// IV+ and V- both map to IRCRA 5; IV+ wins.
const Map<int, String> _ircraToUiaa = {
  1: "II",
  2: "II",
  3: "III",
  4: "IV",
  5: "V-",
  6: "V",
  7: "V+",
  8: "VI-",
  9: "VI",
  10: "VI+",
  11: "VII-",
  12: "VII",
  13: "VII+",
  14: "VIII-",
  15: "VIII-",
  16: "VIII-",
  17: "VIII",
  18: "VIII+",
  19: "VIII+",
  20: "IX-",
  21: "IX",
  22: "IX+",
  23: "X-",
  24: "X-",
  25: "X",
  26: "X+",
  27: "XI-",
  28: "XI",
  29: "XI+",
  30: "XII-",
  31: "XII-",
  32: "XII",
  33: "XII+",
};

// Ewbank: covers IRCRA 1–33, gaps at 13 (5.10d) and 17 (5.11d)
const Map<int, String> _ircraToEwbank = {
  1: "5",
  2: "7",
  3: "8",
  4: "10",
  5: "12",
  6: "13",
  7: "14",
  8: "16",
  9: "17",
  10: "18",
  11: "19",
  12: "20",
  13: "20",
  14: "21",
  15: "22",
  16: "23",
  17: "23",
  18: "24",
  19: "25",
  20: "26",
  21: "27",
  22: "28",
  23: "29",
  24: "30",
  25: "31",
  26: "32",
  27: "33",
  28: "34",
  29: "35",
  30: "36",
  31: "37",
  32: "38",
  33: "39",
};

// British Tech: 14 direct grades covering IRCRA 1–30 ("3" shares IRCRA 3 with "2", "2" wins)
const Map<int, String> _ircraToBritishTech = {
  1: "2",
  2: "2",
  3: "3",
  4: "3",
  5: "4a",
  6: "4b",
  7: "4c",
  8: "4c",
  9: "5a",
  10: "5a",
  11: "5b",
  12: "5b",
  13: "5c",
  14: "5c",
  15: "6a",
  16: "6a",
  17: "6a",
  18: "6b",
  19: "6b",
  20: "6b",
  21: "6c",
  22: "6c",
  23: "6c",
  24: "7a",
  25: "7a",
  26: "7a",
  27: "7b",
  28: "7b",
  29: "7c",
};

// Brazilian: covers IRCRA 1–33
// At shared IRCRA levels, lower grade wins: I<I sup, III sup<IV, IV sup<V
const Map<int, String> _ircraToBrazilian = {
  1: "II",
  2: "II sup",
  3: "II sup",
  4: "III",
  5: "III sup",
  6: "IV",
  7: "IV",
  8: "IV sup",
  9: "V",
  10: "V",
  11: "V sup",
  12: "VI",
  13: "VI sup",
  14: "7a",
  15: "7b",
  16: "7c",
  17: "7c",
  18: "8a",
  19: "8b",
  20: "8c",
  21: "9a",
  22: "9b",
  23: "9c",
  24: "10a",
  25: "10b",
  26: "10c",
  27: "11a",
  28: "11b",
  29: "11c",
  30: "12a",
  31: "12b",
  32: "12c",
  33: "13a",
};

// Saxon: covers IRCRA 1–33, gaps at 2, 7, 11, 15, 19, 24, 31
// Aligned via the YDS column of the Wikipedia free climbing comparison table.
// I and II both map to IRCRA 1; II wins (same as UIAA).
const Map<int, String> _ircraToSaxon = {
  1: "II",
  2: "II",
  3: "III",
  4: "IV",
  5: "V",
  6: "VI",
  7: "VI",
  8: "VIIa",
  9: "VIIb",
  10: "VIIc",
  11: "VIIc",
  12: "VIIIa",
  13: "VIIIb",
  14: "VIIIc",
  15: "VIIIc",
  16: "IXa",
  17: "IXb",
  18: "IXc",
  19: "IXc",
  20: "Xa",
  21: "Xb",
  22: "Xc",
  23: "XIa",
  24: "XIa",
  25: "XIb",
  26: "XIc",
  27: "XIIa",
  28: "XIIb",
  29: "XIIc",
  30: "XIIIa",
  31: "XIIIa",
  32: "XIIIb",
  33: "XIIIc",
};

// Fontainebleau (Bouldering) to IRCRA mapping
const Map<String, int> _fontToIRCRA = {
  "3": 7,
  "4A": 8,
  "4B": 9,
  "4C": 10,
  "5A": 12,
  "5B": 13,
  "5C": 14,
  "6A": 16,
  "6A+": 17,
  "6B": 18,
  "6B+": 18,
  "6C": 19,
  "6C+": 19,
  "7A": 20,
  "7A+": 21,
  "7B": 22,
  "7B+": 23,
  "7C": 24,
  "7C+": 25,
  "8A": 26,
  "8A+": 27,
  "8B": 28,
  "8B+": 29,
  "8C": 30,
  "8C+": 31,
  "9A": 32,
  "9A+": 33,
};

// Hueco (V-scale) to IRCRA mapping
const Map<String, int> _huecoToIRCRA = {
  "VB": 7,
  "V0-": 8,
  "V0": 9,
  "V0+": 10,
  "V1": 12,
  "V2": 14,
  "V3": 16,
  "V4": 18,
  "V5": 19,
  "V6": 20,
  "V7": 21,
  "V8": 22,
  "V9": 24,
  "V10": 25,
  "V11": 26,
  "V12": 27,
  "V13": 28,
  "V14": 29,
  "V15": 30,
  "V16": 31,
  "V17": 32,
  "V18": 33,
};

// French Sport Climbing to IRCRA mapping
const Map<String, int> _frenchToIRCRA = {
  "1": 1,
  "2": 2,
  "3a": 2,
  "3b": 3,
  "3c": 3,
  "4a": 4,
  "4b": 5,
  "4c": 6,
  "5a": 7,
  "5b": 8,
  "5c": 9,
  "6a": 10,
  "6a+": 11,
  "6b": 12,
  "6b+": 13,
  "6c": 14,
  "6c+": 15,
  "7a": 17,
  "7a+": 18,
  "7b": 19,
  "7b+": 20,
  "7c": 21,
  "7c+": 22,
  "8a": 23,
  "8a+": 24,
  "8b": 25,
  "8b+": 26,
  "8c": 27,
  "8c+": 28,
  "9a": 29,
  "9a+": 30,
  "9b": 31,
  "9b+": 32,
  "9c": 33,
};

// YDS (Yosemite Decimal System) to IRCRA mapping
const Map<String, int> _ydsToIRCRA = {
  "5.0": 1,
  "5.1": 1,
  "5.2": 2,
  "5.3": 3,
  "5.4": 5,
  "5.5": 5,
  "5.6": 6,
  "5.7": 7,
  "5.8": 8,
  "5.9": 9,
  "5.10a": 10,
  "5.10b": 11,
  "5.10c": 12,
  "5.10d": 13,
  "5.11a": 14,
  "5.11b": 15,
  "5.11c": 16,
  "5.11d": 17,
  "5.12a": 18,
  "5.12b": 19,
  "5.12c": 20,
  "5.12d": 21,
  "5.13a": 22,
  "5.13b": 23,
  "5.13c": 24,
  "5.13d": 25,
  "5.14a": 26,
  "5.14b": 27,
  "5.14c": 28,
  "5.14d": 29,
  "5.15a": 30,
  "5.15b": 31,
  "5.15c": 32,
  "5.15d": 33,
};

// UIAA to IRCRA mapping
const Map<String, int> _uiaaToIRCRA = {
  "I": 1,
  "II": 1,
  "III": 3,
  "III+": 3,
  "IV-": 3,
  "IV": 4,
  "IV+": 4,
  "V-": 5,
  "V": 6,
  "V+": 7,
  "VI-": 8,
  "VI": 9,
  "VI+": 10,
  "VII-": 11,
  "VII": 12,
  "VII+": 13,
  "VIII-": 14,
  "VIII": 17,
  "VIII+": 18,
  "IX-": 20,
  "IX": 21,
  "IX+": 22,
  "X-": 23,
  "X": 25,
  "X+": 26,
  "XI-": 27,
  "XI": 28,
  "XI+": 29,
  "XII-": 31,
  "XII": 32,
  "XII+": 33,
};

// British Tech to IRCRA mapping
const Map<String, int> _britishTechToIRCRA = {
  "1": 1,
  "2": 2,
  "3": 3,
  "4a": 5,
  "4b": 6,
  "4c": 7,
  "5a": 9,
  "5b": 11,
  "5c": 13,
  "6a": 15,
  "6b": 18,
  "6c": 21,
  "7a": 24,
  "7b": 27,
  "7c": 29,
};

// Brazilian to IRCRA mapping
const Map<String, int> _brazilianToIRCRA = {
  "I": 1,
  "I sup": 1,
  "II": 1,
  "II sup": 2,
  "III": 4,
  "III sup": 5,
  "IV": 6,
  "IV sup": 8,
  "V": 9,
  "V sup": 11,
  "VI": 12,
  "VI sup": 13,
  "7a": 14,
  "7b": 15,
  "7c": 16,
  "8a": 18,
  "8b": 19,
  "8c": 20,
  "9a": 21,
  "9b": 22,
  "9c": 23,
  "10a": 24,
  "10b": 25,
  "10c": 26,
  "11a": 27,
  "11b": 28,
  "11c": 29,
  "12a": 30,
  "12b": 31,
  "12c": 32,
  "13a": 33,
};

// Ewbank to IRCRA mapping
const Map<String, int> _ewbankToIRCRA = {
  "1": 1,
  "2": 1,
  "3": 1,
  "4": 1,
  "5": 1,
  "6": 1,
  "7": 2,
  "8": 3,
  "9": 3,
  "10": 4,
  "11": 4,
  "12": 5,
  "13": 6,
  "14": 7,
  "15": 7,
  "16": 8,
  "17": 9,
  "18": 10,
  "19": 11,
  "20": 12,
  "21": 14,
  "22": 15,
  "23": 16,
  "24": 18,
  "25": 19,
  "26": 20,
  "27": 21,
  "28": 22,
  "29": 23,
  "30": 24,
  "31": 25,
  "32": 26,
  "33": 27,
  "34": 28,
  "35": 29,
  "36": 30,
  "37": 31,
  "38": 32,
  "39": 33,
};

// Saxon (Saxon Switzerland) to IRCRA mapping
// The Saxon scale also weighs commitment and protection, so this is only an
// approximation of the technical difficulty.
const Map<String, int> _saxonToIRCRA = {
  "I": 1,
  "II": 1,
  "III": 3,
  "IV": 4,
  "V": 5,
  "VI": 6,
  "VIIa": 8,
  "VIIb": 9,
  "VIIc": 10,
  "VIIIa": 12,
  "VIIIb": 13,
  "VIIIc": 14,
  "IXa": 16,
  "IXb": 17,
  "IXc": 18,
  "Xa": 20,
  "Xb": 21,
  "Xc": 22,
  "XIa": 23,
  "XIb": 25,
  "XIc": 26,
  "XIIa": 27,
  "XIIb": 28,
  "XIIc": 29,
  "XIIIa": 30,
  "XIIIb": 32,
  "XIIIc": 33,
};
