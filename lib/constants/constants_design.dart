import 'package:flutter/material.dart';

const designPrimaryLight = Color(0xFF39608F);
const designPrimaryDark = Color(0xFFA3C9FE);

const designFocusColorLight = Color(0xFF8B9DC3);
const designFocusColorDark = Color(0xFF00325B);

const designSelectionColorLight = Color(0xFFBCC7DB);
const designSelectionColorDark = Color(0xFF3C4758);

const warningColor = Colors.red;

final filledButtonNonEditStyle =
    FilledButton.styleFrom(backgroundColor: Colors.grey[850]);
const textNonEditStyle = TextStyle(color: Colors.grey);
final textFieldBorderStyle =
    OutlineInputBorder(borderSide: BorderSide(color: Colors.grey[850]!));

const publicIcon = Icons.public_rounded;
const userIcon = Icons.person_rounded;
const historyIcon = Icons.history_rounded;
const userIconSaved = Icons.star;
const userIconNotSaved = Icons.star_border;
const geoIcon = Icons.place_rounded;

const graphColors = [
  Color(0xFF4c72b0),
  Color(0xFFffbe00),
  Color(0xFF55a868),
  Color(0xFFc44e52),
  Color(0xFF8172b3),
  Color(0xFF937860),
  Color(0xFFda8bc3),
  Color(0xFF8c8c8c),
  Color(0xFFccb974),
  Color(0xFF64b5cd),
];

Color styleToColor(String name) {
  switch (name) {
    case "onsight":
      return graphColors[0];
    case "flash":
      return graphColors[1];
    case "sent":
      return graphColors[2];
    case "redpoint":
      return graphColors[3];
    case "toprope":
      return graphColors[4];
    case "attempt":
      return graphColors[5];
    default:
      return graphColors[6];
  }
}
