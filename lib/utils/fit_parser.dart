// agent coded

import 'dart:math';
import 'dart:typed_data';

import 'package:nextcolor/models/core_importedactivity.dart';

/// Thrown when a FIT file cannot be decoded into a usable activity summary.
class FitParseException implements Exception {
  final String message;

  FitParseException(this.message);

  @override
  String toString() => 'FitParseException: $message';
}

// FIT stores lat/long as semicircles: degrees = semicircles * 180 / 2^31.
const double _semicirclesToDegrees = 180.0 / 2147483648.0;

// FIT timestamps count seconds from 1989-12-31T00:00:00Z. Values below
// _minDateTimestamp are seconds since the device was switched on, not dates.
const int _fitEpochSeconds = 631065600;
const int _minDateTimestamp = 0x10000000;

// The `session` message and the numbers of the fields read from it.
const int _sessionMessage = 18;
const int _startTime = 2;
const int _startLat = 3;
const int _startLng = 4;
const int _sport = 5;
const int _totalElapsedTime = 7; // ms
const int _totalTimerTime = 8; // ms
const int _totalDistance = 9; // cm
const int _avgHeartRate = 16;
const int _maxHeartRate = 17;
const int _totalAscent = 22; // m

/// Decodes a Garmin `.fit` file and returns the first activity's summary.
///
/// Uses the FIT `session` message, which carries the device-computed summary
/// (distance, timer time, ascent, heart rate, sport). For a multi-sport file
/// only the first session is imported. A damaged file is read as far as
/// possible; the checksum is not verified. Throws [FitParseException] when the
/// file has no decodable session, start time or duration.
ImportedActivity parseFit(Uint8List bytes) {
  final session = _readFirstSession(bytes);
  if (session == null) {
    throw FitParseException('No activity session found in the FIT file.');
  }

  final startTime = session[_startTime];
  if (startTime == null || startTime < _minDateTimestamp) {
    throw FitParseException('The FIT session has no start time.');
  }

  final durationMs = session[_totalTimerTime] ?? session[_totalElapsedTime];
  if (durationMs == null) {
    throw FitParseException('The FIT session has no duration.');
  }

  final lat = session[_startLat];
  final lng = session[_startLng];
  final hasPosition = lat != null && lng != null;
  final sport = session[_sport];

  return ImportedActivity(
    sport: sport == null ? null : _sportNames[sport] ?? 'other',
    startTime: DateTime.fromMillisecondsSinceEpoch(
        (startTime + _fitEpochSeconds) * 1000),
    durationSeconds: durationMs / 1000,
    distanceMeters: (session[_totalDistance] ?? 0) / 100,
    elevationGainMeters: session[_totalAscent]?.toDouble(),
    avgHeartRate: session[_avgHeartRate],
    maxHeartRate: session[_maxHeartRate],
    startLat: hasPosition ? lat * _semicirclesToDegrees : null,
    startLng: hasPosition ? lng * _semicirclesToDegrees : null,
  );
}

/// Layout of one message type, announced by a definition message.
class _Definition {
  final int message;
  final Endian endian;
  final List<({int number, int size, int baseType})> fields;

  /// Total size of the developer fields that follow [fields].
  final int developerSize;

  _Definition(this.message, this.endian, this.fields, this.developerSize);
}

/// The integer fields of the first session message by field number, without
/// fields the device marked as not set. Null if there is no session.
///
/// A FIT file is a header followed by records. Each record is either a
/// definition, which assigns a message layout to one of 16 local types, or data
/// in the layout its local type was last given.
Map<int, int>? _readFirstSession(Uint8List bytes) {
  // Header: size, protocol version, profile version (2), data size (4), '.FIT'.
  if (bytes.length < 12 || String.fromCharCodes(bytes, 8, 12) != '.FIT') {
    throw FitParseException('This is not a FIT file.');
  }
  final data = ByteData.sublistView(bytes);
  final headerSize = bytes[0];
  final end = min(headerSize + data.getUint32(4, Endian.little), bytes.length);
  final definitions = <int, _Definition>{};
  var pos = headerSize;

  try {
    while (pos < end) {
      final header = data.getUint8(pos++);
      final isCompressed = header & 0x80 != 0;

      if (!isCompressed && header & 0x40 != 0) {
        // Definition: reserved, byte order, message number (2), field count,
        // then number, size and base type of each field.
        final endian = data.getUint8(pos + 1) == 0 ? Endian.little : Endian.big;
        final message = data.getUint16(pos + 2, endian);
        final fieldCount = data.getUint8(pos + 4);
        pos += 5;
        final fields = [
          for (var i = 0; i < fieldCount; i++)
            (
              number: data.getUint8(pos + i * 3),
              size: data.getUint8(pos + i * 3 + 1),
              baseType: data.getUint8(pos + i * 3 + 2),
            )
        ];
        pos += fieldCount * 3;

        var developerSize = 0;
        if (header & 0x20 != 0) {
          final count = data.getUint8(pos++);
          for (var i = 0; i < count; i++) {
            developerSize += data.getUint8(pos + i * 3 + 1);
          }
          pos += count * 3;
        }
        definitions[header & 0x0F] =
            _Definition(message, endian, fields, developerSize);
        continue;
      }

      // Data. A compressed header has room for only 4 local types.
      final localType = isCompressed ? (header >> 5) & 0x03 : header & 0x0F;
      final definition = definitions[localType];
      // Without the layout the record's length is unknown: cannot go on.
      if (definition == null) return null;

      final isSession = definition.message == _sessionMessage;
      final values = <int, int>{};
      for (final field in definition.fields) {
        if (isSession) {
          final value = _readInt(
              data, pos, field.size, field.baseType, definition.endian);
          if (value != null) values[field.number] = value;
        }
        pos += field.size;
      }
      if (isSession) return values;
      pos += definition.developerSize;
    }
  } on RangeError {
    // The file is cut off in the middle of a record.
  }
  return null;
}

/// Reads one integer. Null for the type's "not set" value, and for arrays,
/// text and floating point numbers, which no field read here uses.
int? _readInt(ByteData data, int pos, int size, int baseType, Endian endian) {
  final (value, notSet) = switch ((baseType, size)) {
    (0x00 || 0x02, 1) => (data.getUint8(pos), 0xFF), // enum, uint8
    (0x01, 1) => (data.getInt8(pos), 0x7F),
    (0x83, 2) => (data.getInt16(pos, endian), 0x7FFF),
    (0x84, 2) => (data.getUint16(pos, endian), 0xFFFF),
    (0x85, 4) => (data.getInt32(pos, endian), 0x7FFFFFFF),
    (0x86, 4) => (data.getUint32(pos, endian), 0xFFFFFFFF),
    _ => (0, 0),
  };
  return value == notSet ? null : value;
}

/// FIT `sport` values. [ImportedActivity] matches on these names and turns them
/// into the label shown to the user.
const _sportNames = {
  0: 'generic',
  1: 'running',
  2: 'cycling',
  3: 'transition',
  4: 'fitnessEquipment',
  5: 'swimming',
  6: 'basketball',
  7: 'soccer',
  8: 'tennis',
  9: 'americanFootball',
  10: 'training',
  11: 'walking',
  12: 'crossCountrySkiing',
  13: 'alpineSkiing',
  14: 'snowboarding',
  15: 'rowing',
  16: 'mountaineering',
  17: 'hiking',
  18: 'multisport',
  19: 'paddling',
  20: 'flying',
  21: 'eBiking',
  22: 'motorcycling',
  23: 'boating',
  24: 'driving',
  25: 'golf',
  26: 'hangGliding',
  27: 'horsebackRiding',
  28: 'hunting',
  29: 'fishing',
  30: 'inlineSkating',
  31: 'rockClimbing',
  32: 'sailing',
  33: 'iceSkating',
  34: 'skyDiving',
  35: 'snowshoeing',
  36: 'snowmobiling',
  37: 'standUpPaddleboarding',
  38: 'surfing',
  39: 'wakeboarding',
  40: 'waterSkiing',
  41: 'kayaking',
  42: 'rafting',
  43: 'windsurfing',
  44: 'kitesurfing',
  45: 'tactical',
  46: 'jumpmaster',
  47: 'boxing',
  48: 'floorClimbing',
  49: 'baseball',
  53: 'diving',
  56: 'shooting',
  58: 'winterSport',
  59: 'grinding',
  62: 'hiit',
  63: 'videoGaming',
  64: 'racket',
  65: 'wheelchairPushWalk',
  66: 'wheelchairPushRun',
  67: 'meditation',
  68: 'paraSport',
  69: 'discGolf',
  70: 'teamSport',
  71: 'cricket',
  72: 'rugby',
  73: 'hockey',
  74: 'lacrosse',
  75: 'volleyball',
  76: 'waterTubing',
  77: 'wakesurfing',
  78: 'waterSport',
  79: 'archery',
  80: 'mixedMartialArts',
  81: 'motorSports',
  82: 'snorkeling',
  83: 'dance',
  84: 'jumpRope',
  85: 'poolApnea',
  86: 'mobility',
  87: 'geocaching',
  88: 'canoeing',
};
