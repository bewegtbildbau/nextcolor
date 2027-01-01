import 'dart:developer';

import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/config/app_config.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_mapposition.dart';
import 'package:nextcolor/models/core_sent.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'package:nextcolor/models/core_workout.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_locations.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:provider/provider.dart';

import 'package:nextcolor/models/core_location.dart';

final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

Map sortByValue(Map map) {
  var sortMap = {};
  while (map.isNotEmpty) {
    var highK = "";
    var highV = -1;
    map.forEach((key, value) {
      if (value > highV) {
        highV = value;
        highK = key;
      }
    });
    map.remove(highK);
    sortMap[highK] = highV;
  }
  return sortMap;
}

Map mapTake(Map map, int amount) {
  Map newMap = {};
  int count = 0;
  if (amount > 0) {
    map.forEach((key, value) {
      if (count < amount) newMap[key] = value;
      count++;
    });
  } else {
    return map;
  }
  return newMap;
}

int daysBetween(DateTime from, DateTime to) {
  from = DateTime(from.year, from.month, from.day);
  to = DateTime(to.year, to.month, to.day);
  return (to.difference(from).inHours / 24).round();
}

class Trip {
  String name = "";
  String locationKey = ""; // a [Sessions.locationKey]
  List<DateTime> days = [];
  Map<DateTime, List<Sent>> sents = {};

  Trip(this.name, {this.locationKey = ""});
}

class TotalSent {
  String grade = "";
  String gradeSystem = "";
  String activity = "";
  DateTime date = DateTime(0);

  Map<String, int> styleAmount = {};

  TotalSent(this.grade, this.gradeSystem,
      {String? style, this.activity = "", DateTime? date}) {
    if (style != null) {
      styleAmount[style] = 1;
    }
    if (date != null) {
      this.date = date;
    }
  }

  TotalSent copyWith({
    String? grade,
    String? gradeSystem,
    String? activity,
    DateTime? date,
    Map<String, int>? styleAmount,
  }) {
    TotalSent newTotalSent = TotalSent(
        grade ?? this.grade, gradeSystem ?? this.gradeSystem,
        activity: activity ?? this.activity, date: date ?? this.date);
    newTotalSent.styleAmount = styleAmount ?? Map.from(this.styleAmount);
    return newTotalSent;
  }

  int totalAmount() {
    int total = 0;
    styleAmount.forEach((key, value) {
      total = total + value;
    });
    return total;
  }
}

/// The precise current position. Fails if it is not available, also when the
/// user only allowed approximate location: that can be kilometres off, so it
/// would pick the wrong gym or be saved as the position of a new one.
Future<MapPosition> getPosition() async {
  bool serviceEnabled;
  LocationPermission permission;

  serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    return Future.error('Location services are disabled.');
  }

  permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      return Future.error('Location permissions are denied');
    }
  }

  if (permission == LocationPermission.deniedForever) {
    return Future.error(
        'Location permissions are permanently denied, we cannot request permissions.');
  }

  if (await Geolocator.getLocationAccuracy() ==
      LocationAccuracyStatus.reduced) {
    return Future.error('Only approximate location is allowed.');
  }

  // Always ask for a fresh fix (full accuracy: the position can become that
  // of a new location). A cached fix alone can be stale,
  // e.g. from the drive to the gym or an emulator location that was changed.
  final Future<Position> current = Geolocator.getCurrentPosition();

  // If the fresh fix is slow, fall back to a recent, precise cached one.
  // getLastKnownPosition is not supported on web, hence the try.
  Position? lastKnown;
  try {
    lastKnown = await Geolocator.getLastKnownPosition();
  } catch (_) {}
  if (lastKnown != null &&
      lastKnown.accuracy <= 50 &&
      DateTime.now().difference(lastKnown.timestamp) <
          const Duration(minutes: 2)) {
    try {
      final position =
          await current.timeout(const Duration(milliseconds: 1500));
      return MapPosition(position.latitude, position.longitude);
    } catch (_) {
      return MapPosition(lastKnown.latitude, lastKnown.longitude);
    }
  }

  Position position = await current;

  return MapPosition(position.latitude, position.longitude);
}

Future<geocoding.Placemark> getPlace(MapPosition mapPosition) async {
  List<geocoding.Placemark> placeMarks = await geocoding
      .placemarkFromCoordinates(mapPosition.latitude, mapPosition.longitude);
  return placeMarks.first;
}

Future<MapPosition> getPositionFromAddressFromOpenStreetMap(
    String address) async {
  try {
    final encodedAddress = Uri.encodeComponent(address);

    final response = await http.get(
      Uri.parse(
          'https://nominatim.openstreetmap.org/search?q=$encodedAddress&format=json&limit=1'),
      headers: {
        'User-Agent': 'Nextcolor/1.0', // Replace with your app name
      },
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);

      return MapPosition(
          double.parse(data.first['lat']), double.parse(data.first['lon']));
    } else {
      throw Exception('Failed to load location data: ${response.statusCode}');
    }
  } catch (e) {
    throw Exception('Error fetching location: $e');
  }
}

/// Climbing / bouldering gyms Google Maps knows around [mapPosition], returned
/// as unsaved gym locations (name + position only; city and country are filled
/// in by [getPlace] once the user picks one). Returns an empty list on any
/// error so callers can treat this purely as an optional hint.
Future<List<Location>> getNearbyGymsFromGoogle(MapPosition mapPosition,
    {int radius = googleGymSearchRadius}) async {
  if (!hasGooglePlaces) return [];
  try {
    final response = await http.get(
        Uri.parse('https://maps.googleapis.com/maps/api/place/nearbysearch/json'
            '?location=${mapPosition.latitude},${mapPosition.longitude}'
            '&rankby=distance&keyword=climbing&key=$googlePlacesApiKey'));

    if (response.statusCode != 200) {
      log('Places nearby search error: ${response.statusCode}');
      return [];
    }

    final data = json.decode(response.body);
    if (data['status'] != 'OK') {
      if (data['status'] != 'ZERO_RESULTS') {
        log('Places nearby search status: ${data['status']} ${data['error_message'] ?? ''}');
      }
      return [];
    }

    List<Location> gyms = [];
    for (final result in data['results'] as List<dynamic>) {
      final geometry = result['geometry']?['location'];
      final name = result['name']?.toString() ?? '';
      if (geometry == null || name.isEmpty) continue;
      if (result['business_status'] == 'CLOSED_PERMANENTLY') continue;

      final gym = Location(name);
      gym.type = [jsonLocationTypeGym];
      gym.mapPosition = MapPosition((geometry['lat'] as num).toDouble(),
          (geometry['lng'] as num).toDouble());
      // Google treats radius as a preference, not a hard limit, especially
      // with a keyword — results can be tens of km away, so enforce it here.
      if (distanceBetween(mapPosition, gym.mapPosition) > radius) continue;
      gyms.add(gym);
    }
    return gyms;
  } catch (e) {
    log('Error fetching nearby gyms from Google: $e');
    return [];
  }
}

Future<geocoding.Placemark?> getPlacemarkFromOpenStreetMap(
    MapPosition mapPosition) async {
  try {
    final response = await http.get(
      Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=${mapPosition.latitude}&lon=${mapPosition.longitude}&addressdetails=1'),
      headers: {
        'User-Agent': 'Nextcolor/1.0', // Required by Nominatim
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final address = data['address'] as Map<String, dynamic>? ?? {};

      return geocoding.Placemark(
        name: data['display_name'] ?? '',
        street:
            "${address['house_number']?.toString() ?? ''} ${address['road']?.toString() ?? ''}",
        isoCountryCode: address['country_code']?.toString().toUpperCase() ?? '',
        country: address['country']?.toString() ?? '',
        postalCode: address['postcode']?.toString() ?? '',
        administrativeArea: address['state']?.toString() ?? '',
        subAdministrativeArea: address['county']?.toString() ?? '',
        locality: address['city']?.toString() ??
            address['town']?.toString() ??
            address['village']?.toString() ??
            address['municipality']?.toString(),
        subLocality: address['suburb']?.toString() ??
            address['neighbourhood']?.toString() ??
            '',
        thoroughfare: address['road']?.toString() ?? '',
        subThoroughfare: address['house_number']?.toString() ?? '',
      );
    } else {
      log('OpenStreetMap API error: ${response.statusCode}');
      return null;
    }
  } catch (e) {
    log('Error fetching placemark from OpenStreetMap: $e');
    return null;
  }
}

double distanceBetween(MapPosition startMap, MapPosition endMap) =>
    startMap.distanceTo(endMap);

Color multiplyColorSaturation(Color color, double multiply) {
  return HSLColor.fromColor(color)
      .withSaturation(HSLColor.fromColor(color).saturation * multiply)
      .toColor();
}

// Color increaseColorLightness(Color color, double increment) {
//   var hslColor = HSLColor.fromColor(color);
//   var newValue = min(max(hslColor.lightness + increment, 0.0), 1.0);
//   return hslColor.withLightness(newValue).toColor();
// }
//
// Color increaseColorHue(Color color, double increment) {
//   var hslColor = HSLColor.fromColor(color);
//   var newValue = min(max(hslColor.lightness + increment, 0.0), 360.0);
//   return hslColor.withHue(newValue).toColor();
// }

/// combine workouts on activities (no double activities but double workouts)\
/// activitiesA get priority in combining\
/// should be user > previous > public
List<Activity> combineWorkouts(
    List<Activity> activitiesA, List<Activity> activitiesB) {
  List<Activity> combinedActivities = [];
  // add everything from activitiesA
  for (Activity activity in activitiesA) {
    if (!combinedActivities
        .any((combinedActivity) => combinedActivity.name == activity.name)) {
      combinedActivities.add(activity.copyWith());
    } else {
      log("double while combining");
      log(activity.name);
    }
  }
  for (Activity activity in activitiesB) {
    // check if activity from activities B exists in combinedActivities already
    if (!combinedActivities
        .any((combinedActivity) => combinedActivity.name == activity.name)) {
      // if not then add it
      combinedActivities.add(activity.copyWith());
    } else {
      // if it exists add all workouts and boards
      if (combinedActivities
              .where(
                  (combinedActivity) => combinedActivity.name == activity.name)
              .length >
          1) {
        log("multiple activities ${activity.name} while combining");
      }
      combinedActivities
          .firstWhere(
              (combinedActivity) => combinedActivity.name == activity.name)
          .workouts
          .addAll(activity.workouts);
      combinedActivities
          .firstWhere(
              (combinedActivity) => combinedActivity.name == activity.name)
          .boards
          .addAll(activity.boards);
      final combinedActivity = combinedActivities.firstWhere(
          (combinedActivity) => combinedActivity.name == activity.name);
      for (Field field in activity.fields) {
        combinedActivity.addField(field);
      }
    }
    // sort workouts alphabetically
    activity.workouts.sort((a, b) => removeDiacritics(a.name.toLowerCase())
        .compareTo(removeDiacritics(b.name.toLowerCase())));
    activity.boards.sort((a, b) => removeDiacritics(a.name.toLowerCase())
        .compareTo(removeDiacritics(b.name.toLowerCase())));
  }
  // sort activities alphabetically
  combinedActivities.sort((a, b) => removeDiacritics(a.name.toLowerCase())
      .compareTo(removeDiacritics(b.name.toLowerCase())));
  return combinedActivities;
}

/// merge activities on the exercise level\
/// no double activities/workouts/exercises\
/// priority on exercises are user > previous > public
List<Activity> mergeActivities(List<Activity> allActivities) {
  List<Activity> mergeActivities = [];

  for (Activity activity in allActivities) {
    // activity does not exist so add it to list without workouts (as there could be doubles)
    if (!mergeActivities
        .any((mergedActivity) => mergedActivity.name == activity.name)) {
      mergeActivities
          .add(activity.copyWith(workouts: [], boards: [], fields: []));
    }

    if (mergeActivities
            .where((mergedActivity) => mergedActivity.name == activity.name)
            .length >
        1) {
      log("multiple activities ${activity.name} while merging");
    }
    Activity mergeActivity = mergeActivities
        .firstWhere((mergedActivity) => mergedActivity.name == activity.name);

    for (Workout workout in activity.workouts) {
      // workout does not exist so add it to list without exercises (as there could be doubles)
      if (!mergeActivity.workouts
          .any((mergedWorkout) => mergedWorkout.name == workout.name)) {
        mergeActivity.workouts.add(workout.copyWith(exercises: []));
      }

      if (mergeActivity.workouts
              .where((mergeWorkout) => mergeWorkout.name == workout.name)
              .length >
          1) {
        log("multiple workouts ${workout.name} while merging");
      }
      Workout mergeWorkout = mergeActivity.workouts
          .firstWhere((mergeWorkout) => mergeWorkout.name == workout.name);

      for (Exercise exercise in workout.exercises) {
        // exercise does not exist so let's add it
        if (!mergeWorkout.exercises
            .any((mergeExercise) => mergeExercise.name == exercise.name)) {
          mergeWorkout.exercises.add(exercise.copyWith());
        } else {
          // at least one exercise with that name exists

          // check if exercise with same fields exists
          bool sameFields = false;
          Exercise? existingExercise;
          for (Exercise mergedExercise in mergeWorkout.exercises
              .where((mergeExercise) => mergeExercise.name == exercise.name)) {
            if ((exercise.fields.map((f) => f.name).toList()..sort())
                    .toString() ==
                (mergedExercise.fields.map((f) => f.name).toList()..sort())
                    .toString()) {
              // if one is found that is the same then quit the search
              sameFields = true;
              existingExercise = mergedExercise;
              break;
            }
          }

          if (!sameFields) {
            // it does not exist with same fields so lets add it
            mergeWorkout.exercises.add(exercise.copyWith());
          } else {
            // prioritizing user over public over previous
            if (existingExercise != null) {
              if (existingExercise.public) {
                if (!exercise.public ||
                    (exercise.previous && !existingExercise.previous)) {
                  existingExercise = exercise;
                }
              }
            }
          }
        }
      }
      // sorting would break default order saving
      // mergeWorkout.exercises.sort((a, b) =>
      //     removeDiacritics(a.name.toLowerCase())
      //         .compareTo(removeDiacritics(b.name.toLowerCase())));
    }
    mergeActivity.workouts.sort((a, b) => removeDiacritics(a.name.toLowerCase())
        .compareTo(removeDiacritics(b.name.toLowerCase())));

    for (Board board in activity.boards) {
      // board does not exist so add it to list
      if (!mergeActivity.boards
          .any((mergedBoard) => mergedBoard.name == board.name)) {
        mergeActivity.boards.add(board.copyWith());
      } else {
        // prioritizing user over public over previous
        if (mergeActivity.boards
                .where((mergeBoard) => mergeBoard.name == board.name)
                .length >
            1) {
          log("multiple boards ${board.name} while merging");
        }
        final existingIndex = mergeActivity.boards
            .indexWhere((mergedBoard) => mergedBoard.name == board.name);
        final Board existingBoard = mergeActivity.boards[existingIndex];
        if (existingBoard.public) {
          if (!board.public || (board.previous && !existingBoard.previous)) {
            mergeActivity.boards[existingIndex] = board.copyWith();
          }
        }
      }
    }
    mergeActivity.boards.sort((a, b) => removeDiacritics(a.name.toLowerCase())
        .compareTo(removeDiacritics(b.name.toLowerCase())));

    for (Field field in activity.fields) {
      // field does not exist so add it to list
      if (!mergeActivity.fields
          .any((mergedField) => mergedField.name == field.name)) {
        mergeActivity.fields.add(field.copyWith());
      } else {
        // prioritizing user over public over previous
        final existingIndex = mergeActivity.fields
            .indexWhere((mergedField) => mergedField.name == field.name);
        final Field existingField = mergeActivity.fields[existingIndex];
        if (existingField.public) {
          if (!field.public || (field.previous && !existingField.previous)) {
            mergeActivity.fields[existingIndex] = field.copyWith();
          }
        }
      }
    }
  }
  mergeActivities.sort((a, b) => removeDiacritics(a.name.toLowerCase())
      .compareTo(removeDiacritics(b.name.toLowerCase())));

  return mergeActivities;
}

List<Activity> getAllWorkouts(BuildContext context) {
  List<Activity> activities = [];
  if (context.read<AppData>().userSourceSelection == "all") {
    activities = combineWorkouts(
      combineWorkouts(
        context.read<ActivityPresets>().userActivities,
        context.read<Sessions>().allActivities(),
      ),
      context.read<ActivityPresets>().publicActivities,
    );
  } else if (context.read<AppData>().userSourceSelection == "previous") {
    activities = context.read<Sessions>().allActivities();
  } else if (context.read<AppData>().userSourceSelection == "user") {
    activities = context.read<ActivityPresets>().userActivities;
  } else if (context.read<AppData>().userSourceSelection == "public") {
    activities = context.read<ActivityPresets>().publicActivities;
  }
  return activities;
}

List<Activity> getAllExercises(BuildContext context) {
  List<Activity> activities = [];
  if (context.read<AppData>().userSourceSelection == "all") {
    activities = [
      ...context.read<ActivityPresets>().userActivities,
      ...context.read<Sessions>().allActivities(),
      ...context.read<ActivityPresets>().publicActivities,
    ];
  } else if (context.read<AppData>().userSourceSelection == "previous") {
    activities = context.read<Sessions>().allActivities();
  } else if (context.read<AppData>().userSourceSelection == "user") {
    activities = context.read<ActivityPresets>().userActivities;
  } else if (context.read<AppData>().userSourceSelection == "public") {
    activities = context.read<ActivityPresets>().publicActivities;
  }
  return activities;
}

List<Location> mergeLocations(List<Location> allLocations, bool oneSource) {
  Map<String, Location> mergedLocations = {};
  for (var location in allLocations) {
    if (oneSource) {
      String key =
          '${location.name.toLowerCase()}_${location.city.toLowerCase()}_${location.country.toLowerCase()}';
      if (!mergedLocations.containsKey(key)) {
        mergedLocations[key] = location;
      } else {
        Location existing = mergedLocations[key]!;
        if (location.public) {
          mergedLocations[key] = location;
        } else if (!existing.public && !location.previous) {
          mergedLocations[key] = location;
        }
      }
    } else {
      String sourceTag = location.public
          ? 'public'
          : location.previous
              ? 'previous'
              : 'user';
      String key =
          '${sourceTag}_${location.name.toLowerCase()}_${location.city.toLowerCase()}_${location.country.toLowerCase()}';
      if (!mergedLocations.containsKey(key)) {
        mergedLocations[key] = location;
      }
    }
  }
  return mergedLocations.values.toList();
}

int locationSourcePriority(Location l) {
  if (l.public) return 0; // public first
  if (!l.previous) return 1; // user second
  return 2; // previous last
}

int sourcePriority({required bool public, required bool previous}) {
  if (!public && !previous) return 0; // user first
  if (previous) return 1; // previous second
  return 2; // public last
}

IconData sourceIcon(
    {required bool public, required bool previous, bool geo = false}) {
  if (geo) return geoIcon;
  if (previous) return historyIcon;
  if (public) return publicIcon;
  return userIconSaved;
}

Map<String, List<T>> groupBySource<T>(
  List<T> items,
  String Function(T) getName,
  bool Function(T) isPublic,
  bool Function(T) isPrevious,
) {
  Map<String, List<T>> grouped = {};
  for (T item in items) {
    String key = getName(item).toLowerCase();
    grouped.putIfAbsent(key, () => []);
    bool public = isPublic(item);
    bool previous = isPrevious(item);
    if (!grouped[key]!.any((existing) =>
        isPublic(existing) == public && isPrevious(existing) == previous)) {
      grouped[key]!.add(item);
    }
  }
  for (var entry in grouped.entries) {
    entry.value.sort((a, b) =>
        sourcePriority(public: isPublic(a), previous: isPrevious(a)).compareTo(
            sourcePriority(public: isPublic(b), previous: isPrevious(b))));
  }
  return grouped;
}

Map<String, List<Activity>> groupAllActivities(BuildContext context) {
  String selection = context.read<AppData>().userSourceSelection;

  List<Activity> userActivities = (selection == "all" || selection == "user")
      ? context.read<ActivityPresets>().userActivities
      : [];
  List<Activity> previousActivities =
      (selection == "all" || selection == "previous")
          ? context.read<Sessions>().allActivities()
          : [];
  List<Activity> publicActivities =
      (selection == "all" || selection == "public")
          ? context.read<ActivityPresets>().publicActivities
          : [];

  Map<String, List<Activity>> activitiesPerSource = {};

  for (Activity activity in userActivities) {
    String key = activity.name.toLowerCase();
    activitiesPerSource.putIfAbsent(key, () => []);
    if (!activitiesPerSource[key]!.any((a) => !a.public && !a.previous)) {
      activitiesPerSource[key]!.add(activity);
    }
  }
  for (Activity activity in previousActivities) {
    String key = activity.name.toLowerCase();
    activitiesPerSource.putIfAbsent(key, () => []);
    if (!activitiesPerSource[key]!.any((a) => a.previous)) {
      activitiesPerSource[key]!.add(activity);
    }
  }
  for (Activity activity in publicActivities) {
    String key = activity.name.toLowerCase();
    activitiesPerSource.putIfAbsent(key, () => []);
    if (!activitiesPerSource[key]!.any((a) => a.public)) {
      activitiesPerSource[key]!.add(activity);
    }
  }

  for (var entry in activitiesPerSource.entries) {
    entry.value.sort((a, b) =>
        sourcePriority(public: a.public, previous: a.previous)
            .compareTo(sourcePriority(public: b.public, previous: b.previous)));
  }

  return activitiesPerSource;
}

List<Location> getAllLocations(BuildContext context) {
  List<Location> locations = [];
  if (context.read<AppData>().userSourceSelection == "all") {
    locations.addAll(context.read<LocationPresets>().locations);
    locations.addAll(context.read<Sessions>().allLocations());
    locations = mergeLocations(locations, false);
  } else if (context.read<AppData>().userSourceSelection == "previous") {
    locations.addAll(context.read<Sessions>().allLocations());
    locations = mergeLocations(locations, true);
  } else if (context.read<AppData>().userSourceSelection == "user") {
    locations.addAll(context
        .read<LocationPresets>()
        .locations
        .where((location) => !location.public));
  } else if (context.read<AppData>().userSourceSelection == "public") {
    locations.addAll(context
        .read<LocationPresets>()
        .locations
        .where((location) => location.public));
  }
  return locations;
}

Map<Location, int> getCloseLocations(
    List<Location> locations, MapPosition mapPosition) {
  int amount = closeLocationsAmount;

  Map<Location, int> closeLocations = {};

  if (mapPosition.isNotEmpty) {
    for (Location location in locations) {
      if (location.mapPosition.isNotEmpty) {
        closeLocations[location.copyWith()] =
            distanceBetween(mapPosition, location.mapPosition).toInt();
      }
    }
  }

  Map<Location, int> sortMap = {};
  while (closeLocations.isNotEmpty) {
    var highK = Location("");
    var highV = 0x1FFFFFFFFFFFFF;
    closeLocations.forEach((key, value) {
      if (value < highV) {
        highV = value;
        highK = key;
      }
    });
    closeLocations.remove(highK);
    sortMap[highK] = highV;
  }

  closeLocations = sortMap;

  Map<Location, int> smallMap = {};
  int count = 0;
  if (amount > 0) {
    closeLocations.forEach((key, value) {
      if (count < amount) smallMap[key] = value;
      count++;
    });
  }

  return smallMap;
}

String checkForDuplicates(List<Activity> activities) {
  String duplicates = '';
  final activityNames = <String>{};
  for (final activity in activities) {
    if (!activityNames.add(activity.name)) {
      final message = 'Duplicate activity found: ${activity.name}';
      log(message);
      duplicates += '$message\n';
    }

    final boardNames = <String>{};
    for (final board in activity.boards) {
      if (!boardNames.add(board.name)) {
        final message =
            'Duplicate board found in activity ${activity.name}: ${board.name}';
        log(message);
        duplicates += '$message\n';
      }
    }

    final activityFieldNames = <String>{};
    for (final field in activity.fields) {
      if (!activityFieldNames.add(field.name)) {
        final message =
            'Duplicate field found in activity ${activity.name}: ${field.name}';
        log(message);
        duplicates += '$message\n';
      }
    }

    final workoutNames = <String>{};
    for (final workout in activity.workouts) {
      if (!workoutNames.add(workout.name)) {
        final message =
            'Duplicate workout found in activity ${activity.name}: ${workout.name}';
        log(message);
        duplicates += '$message\n';
      }

      final exerciseNames = <String>{};
      for (final exercise in workout.exercises) {
        if (!exerciseNames.add(exercise.name)) {
          final message =
              'Duplicate exercise found in workout ${workout.name} (activity ${activity.name}): ${exercise.name}';
          log(message);
          duplicates += '$message\n';
        }

        final fieldNames = <String>{};
        for (final field in exercise.fields) {
          if (!fieldNames.add(field.name)) {
            final message =
                'Duplicate field found in exercise ${exercise.name} (workout ${workout.name}, activity ${activity.name}): ${field.name}';
            log(message);
            duplicates += '$message\n';
          }
        }
      }
    }
  }
  return duplicates;
}

String relativeTime(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return "just now";
  if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
  if (diff.inHours < 24) return "${diff.inHours}h ago";
  if (diff.inDays < 7) return "${diff.inDays}d ago";
  if (diff.inDays < 30) return "${(diff.inDays / 7).floor()}w ago";
  if (diff.inDays < 365) return "${(diff.inDays / 30).floor()}mo ago";
  return "${(diff.inDays / 365).floor()}y ago";
}

class AutocompleteEntry {
  final String text;
  final String type;

  const AutocompleteEntry(this.text, this.type);

  @override
  bool operator ==(Object other) =>
      other is AutocompleteEntry && text == other.text && type == other.type;

  @override
  int get hashCode => Object.hash(text, type);

  @override
  String toString() => text;
}
