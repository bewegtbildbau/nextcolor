import 'package:flutter/material.dart';

const appName = "Nextcolor";

const maxInitialActivities = 3; // for loading initial session activities
const maxInitialWorkouts = 3;
const maxInitialBoards = 3;
const recentDays = 300; // for loading previous sessions data
const distanceSearchRadius = 2000;
// radius in meters within which two locations count as the same place
const sameLocationRadius = 100;
const closeLocationsAmount = 3;
const recentLocationsAmount = 3;
// radius in meters for suggesting Google Maps gyms that aren't a location yet
const googleGymSearchRadius = 2000;

const weeklyPublicSubmissionLimit = 21;
const weeklyPublicDirectSubmissionLimit = 7;

// ignore: constant_identifier_names
enum FieldType { Number, Time, Text }

enum DataType { public, pending, user }

// old system was converted to hours with this end2023
// final List<double> durationSteps = [0.25, 0.5, 1, 1.5, 2, 3, 4, 6, 8];

// old system to borgCR10 conversion used end 2023
// 0 : 2, 1 : 4, 2 : 6, 3 : 8, 4 : 10
// final List<String> exertionDescription = [
//   'very light',
//   'light',
//   'hard',
//   'very hard',
//   'extremely hard'
// ];

// The Borg Rating of Perceived Exertion (RPE) scale
// adaptation used from lattice training
// https://latticetraining.com/2022/05/08/rate-of-perceived-exertion-in-training/
final List<String> borgCR10 = [
  'resting',
  'very easy',
  'easy',
  'moderate',
  'challenging',
  'hard',
  'really hard',
  'very hard',
  'extremely hard',
  'maximal'
];

List<String> boulderingColors = <String>[
  "White",
  "Grey",
  "Black",
  "Pink",
  "Red",
  "Deep Orange",
  "Orange",
  "Amber",
  "Brown",
  "Yellow",
  "Lime",
  "Green",
  "Light Green",
  "Teal",
  "Blue Grey",
  "Cyan",
  "Blue",
  "Light Blue",
  "Indigo",
  "Purple",
  "Deep Purple"
];

Color stringToColor(name) {
  switch (name) {
    case "White":
      return Colors.white;
    case "Grey":
      return Colors.grey;
    case "Black":
      return Colors.black;
    case "Pink":
      return Colors.pink;
    case "Red":
      return Colors.red;
    case "Deep Orange":
      return Colors.deepOrange;
    case "Orange":
      return Colors.orange;
    case "Amber":
      return Colors.amber;
    case "Brown":
      return Colors.brown;
    case "Yellow":
      return Colors.yellow;
    case "Lime":
      return Colors.lime;
    case "Green":
      return Colors.green;
    case "Light Green":
      return Colors.lightGreen;
    case "Teal":
      return Colors.teal;
    case "Blue Grey":
      return Colors.blueGrey;
    case "Cyan":
      return Colors.cyan;
    case "Blue":
      return Colors.blue;
    case "Light Blue":
      return Colors.lightBlue;
    case "Indigo":
      return Colors.indigo;
    case "Purple":
      return Colors.purple;
    case "Deep Purple":
      return Colors.deepPurple;
    default:
      return Colors.white;
  }
}

final boulderingGradingSystems = [
  "Fontainebleau", // first is default
  "Hueco",
];

final climbingGradingSystems = [
  "French", // first is default
  "YDS",
  "UIAA",
  "Ewbank",
  "British Tech",
  "Brazilian",
  "Saxon",
];

const String ircraGradeSystem = "IRCRA";

List<String> getBoulderingGradingSystemList(String name) {
  switch (name) {
    case "Fontainebleau":
      return fontainebleauGrades;
    case "Hueco":
      return huecoGrades;
    default:
      return fontainebleauGrades;
  }
}

List<String> getClimbingGradingSystemList(String name) {
  switch (name) {
    case "French":
      return frenchGrades;
    case "YDS":
      return ydsGrades;
    case "UIAA":
      return uiaaGrades;
    case "Ewbank":
      return ewbankGrades.map((e) => e.toString()).toList();
    case "British Tech":
      return britishTechGrades;
    case "Brazilian":
      return brazilianGrades;
    case "Saxon":
      return saxonGrades;
    default:
      return uiaaGrades;
  }
}

final fontainebleauGrades = [
  "3",
  "4A",
  "4B",
  "4C",
  "5A",
  "5B",
  "5C",
  "6A",
  "6A+",
  "6B",
  "6B+",
  "6C",
  "6C+",
  "7A",
  "7A+",
  "7B",
  "7B+",
  "7C",
  "7C+",
  "8A",
  "8A+",
  "8B",
  "8B+",
  "8C",
  "8C+",
  "9A"
];

final huecoGrades = [
  "VB",
  "V0-",
  "V0",
  "V0+",
  "V1",
  "V2",
  "V3",
  "V4",
  "V5",
  "V6",
  "V7",
  "V8",
  "V9",
  "V10",
  "V11",
  "V12",
  "V13",
  "V14",
  "V15",
  "V16",
  "V17",
];

final uiaaGrades = [
  "I",
  "II",
  "III",
  "III+",
  "IV-",
  "IV",
  "IV+",
  "V-",
  "V",
  "V+",
  "VI-",
  "VI",
  "VI+",
  "VII-",
  "VII",
  "VII+",
  "VIII-",
  "VIII",
  "VIII+",
  "IX-",
  "IX",
  "IX+",
  "X-",
  "X",
  "X+",
  "XI-",
  "XI",
  "XI+",
  "XII-",
  "XII",
  "XII+"
];

final ydsGrades = [
  "5.0",
  "5.1",
  "5.2",
  "5.3",
  "5.4",
  "5.5",
  "5.6",
  "5.7",
  "5.8",
  "5.9",
  "5.10a",
  "5.10b",
  "5.10c",
  "5.10d",
  "5.11a",
  "5.11b",
  "5.11c",
  "5.11d",
  "5.12a",
  "5.12b",
  "5.12c",
  "5.12d",
  "5.13a",
  "5.13b",
  "5.13c",
  "5.13d",
  "5.14a",
  "5.14b",
  "5.14c",
  "5.14d",
  "5.15a",
  "5.15b",
  "5.15c",
  "5.15d",
];

final frenchGrades = [
  "1",
  "2",
  "3a",
  "3b",
  "3c",
  "4a",
  "4b",
  "4c",
  "5a",
  "5b",
  "5c",
  "6a",
  "6a+",
  "6b",
  "6b+",
  "6c",
  "6c+",
  "7a",
  "7a+",
  "7b",
  "7b+",
  "7c",
  "7c+",
  "8a",
  "8a+",
  "8b",
  "8b+",
  "8c",
  "8c+",
  "9a",
  "9a+",
  "9b",
  "9b+",
  "9c",
];

final ewbankGrades = List.generate(36, (index) => index + 4);

final climbingStyles = ["onsight", "flash", "redpoint", "toprope", "attempt"];

final boulderingStyles = ["flash", "sent", "attempt"];

// British Tech grades
final britishTechGrades = [
  "1",
  "2",
  "3",
  "4a",
  "4b",
  "4c",
  "5a",
  "5b",
  "5c",
  "6a",
  "6b",
  "6c",
  "7a",
  "7b",
  "7c",
];

// Brazilian grades
final brazilianGrades = [
  "I",
  "I sup",
  "II",
  "II sup",
  "III",
  "III sup",
  "IV",
  "IV sup",
  "V",
  "V sup",
  "VI",
  "VI sup",
  "7a",
  "7b",
  "7c",
  "8a",
  "8b",
  "8c",
  "9a",
  "9b",
  "9c",
  "10a",
  "10b",
  "10c",
  "11a",
  "11b",
  "11c",
  "12a",
  "12b",
  "12c",
  "13a",
];

// Saxon grades (Saxon Switzerland / Elbsandstein)
// a/b/c subdivisions are only used from VII onwards
final saxonGrades = [
  "I",
  "II",
  "III",
  "IV",
  "V",
  "VI",
  "VIIa",
  "VIIb",
  "VIIc",
  "VIIIa",
  "VIIIb",
  "VIIIc",
  "IXa",
  "IXb",
  "IXc",
  "Xa",
  "Xb",
  "Xc",
  "XIa",
  "XIb",
  "XIc",
  "XIIa",
  "XIIb",
  "XIIc",
  "XIIIa",
  "XIIIb",
  "XIIIc",
];
