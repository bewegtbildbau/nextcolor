// agent coded

import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_session.dart';

/// Source-agnostic summary of an imported activity (from a Garmin FIT file today,
/// a Garmin Connect API response tomorrow). The parser produces this DTO and the
/// [toSession] mapper turns it into a nextcolor [Session] with activity-level
/// [Field]s — keeping the decode and mapping layers decoupled.
class ImportedActivity {
  /// FIT `sport` name, e.g. `running`, `walking`, `hiking` (may be null).
  final String? sport;

  final DateTime startTime;
  final double durationSeconds;
  final double distanceMeters;
  final double? elevationGainMeters;
  final int? avgHeartRate;
  final int? maxHeartRate;

  /// Start coordinates in decimal degrees (already converted from FIT semicircles).
  final double? startLat;
  final double? startLng;

  ImportedActivity({
    required this.startTime,
    required this.durationSeconds,
    required this.distanceMeters,
    this.sport,
    this.elevationGainMeters,
    this.avgHeartRate,
    this.maxHeartRate,
    this.startLat,
    this.startLng,
  });

  double get distanceKm => distanceMeters / 1000.0;

  double get durationMinutes => durationSeconds / 60.0;

  /// Pace in minutes per kilometre, or null when distance is zero.
  double? get paceMinPerKm =>
      distanceKm > 0 ? durationMinutes / distanceKm : null;

  /// Average speed in km/h, or null when duration is zero.
  double? get speedKmh =>
      durationSeconds > 0 ? distanceKm / (durationSeconds / 3600.0) : null;

  /// FIT sports where speed (km/h) is the natural metric instead of pace.
  static const _speedSports = {'cycling', 'ebiking', 'motorcycling'};

  /// True for wheeled sports, which report speed rather than pace.
  bool get usesSpeed => _speedSports.contains(sport?.toLowerCase());

  /// FIT sports where any recorded distance is GPS drift rather than real
  /// movement (spelled as FIT `sport` enum names).
  static const _noDistanceSports = {
    'rockClimbing',
    'floorClimbing',
    'training', // strength, yoga, pilates, cardio
    'hiit',
    'meditation',
    'mobility',
    'jumpRope',
    'poolApnea',
    'boxing',
    'mixedMartialArts',
    'dance',
  };

  /// True when distance-based fields (distance, pace/speed, elevation) make
  /// sense: the device measured a distance and the sport isn't one where that
  /// distance is just noise.
  bool get hasDistance =>
      distanceMeters > 0 && !_noDistanceSports.contains(sport);

  bool get hasStartPosition => startLat != null && startLng != null;

  /// Activity type taken straight from the FIT `sport`, prettified for display
  /// (e.g. `running` → "Running", `mountaineering` → "Mountaineering"). Falls
  /// back to [jsonActivityTypeRunning] when the file carries no usable sport.
  String get defaultActivityType {
    final raw = sport;
    if (raw == null || raw.isEmpty || raw.toLowerCase() == 'generic') {
      return jsonActivityTypeRunning;
    }
    return _prettifySport(raw);
  }

  /// Turns a FIT sport identifier into a human label: splits camelCase and
  /// underscores into words and capitalises each (e.g. `trailRunning` →
  /// "Trail Running", `hiking` → "Hiking").
  static String _prettifySport(String raw) {
    final spaced = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      final c = raw[i];
      final isUpper = c.toUpperCase() == c && c.toLowerCase() != c;
      final prevIsLower = i > 0 && raw[i - 1].toLowerCase() == raw[i - 1];
      if (isUpper && prevIsLower) spaced.write(' ');
      spaced.write(c);
    }
    return spaced
        .toString()
        .split(RegExp(r'[\s_]+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  /// Builds a [Session] holding one [Activity] whose fields are the numeric
  /// metrics. Duration maps to [Session.duration] in hours.
  Session toSession({required String activityType, double? exertionLevel}) {
    final session = Session();
    session.date = startTime;
    session.duration = durationSeconds / 3600.0; // Session.duration is in hours
    session.exertionLevel = exertionLevel;
    session.notes = "Imported from fit file";

    final activity = Activity(activityType);
    final fields = <Field>[];

    if (hasDistance) {
      fields.add(Field(
          jsonFieldDistance, FieldType.Number, distanceKm.toStringAsFixed(2)));

      if (usesSpeed) {
        final speed = speedKmh;
        if (speed != null) {
          fields.add(Field(
              jsonFieldSpeed, FieldType.Number, speed.toStringAsFixed(1)));
        }
      } else {
        final pace = paceMinPerKm;
        if (pace != null) {
          fields.add(
              Field(jsonFieldPace, FieldType.Number, pace.toStringAsFixed(2)));
        }
      }
      if (elevationGainMeters != null) {
        fields.add(Field(jsonFieldElevationGain, FieldType.Number,
            elevationGainMeters!.round().toString()));
      }
    }
    if (avgHeartRate != null) {
      fields.add(Field(
          jsonFieldAvgHeartRate, FieldType.Number, avgHeartRate!.toString()));
    }
    if (maxHeartRate != null) {
      fields.add(Field(
          jsonFieldMaxHeartRate, FieldType.Number, maxHeartRate!.toString()));
    }

    activity.fields = fields;
    session.activities = [activity];
    return session;
  }
}
