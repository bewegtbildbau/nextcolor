import 'dart:developer';
import 'package:nextcolor/data/doc_store.dart';
import 'package:geocoding/geocoding.dart';
import 'package:nextcolor/models/core_mapposition.dart';

import '../constants/constants_general.dart';
import '../constants/constants_json.dart';

class FlaggedLocation {
  final Location location;
  final List<Map<String, dynamic>> flags;

  FlaggedLocation(this.location, this.flags);

  int get flagCount => flags.length;
}

class Location {
  String name = "";
  String id = ""; // through firebase and mostly used for FB saving
  String city = "";
  String country = "";
  List<String> type = [];
  List<String> gymGradingColors = [];
  List<String> gymGradingNames = [];
  List<String> gymSpecialsColors = [];
  List<String> gymSpecialsNames = [];
  String climbingGradeSystem = "";
  String boulderingGradeSystem = "";
  MapPosition mapPosition = MapPosition(0, 0);
  DateTime lastModified = DateTime.now();

  // should rather be enum publicationType: public, pending, user?
  // enum PublicationStatus { public, pending, user }
  bool public = false;
  bool pending = false;
  bool previous = false;

  // String publicID = "";

  Map notIngested = {};

  Location(this.name) {
    name = name.trim();
  }

  Location.fromJsonFB(Map<String, dynamic> location, {String importID = ""}) {
    if (location.containsKey(jsonLastModifiedFB)) {
      if (location[jsonLastModifiedFB] != null) {
        try {
          lastModified = parseDateTime(location[jsonLastModifiedFB]);
        } catch (e) {
          log("location lastmodified bug");
          log(e.toString());
        }
        location.remove(jsonLastModifiedFB);
      } else {
        log("no timestamp for $id");
        log(location.toString());
      }
    }

    if (location.containsKey(jsonID)) {
      id = location[jsonID];
    }

    if (importID.isNotEmpty) {
      id = importID;
    }

    name = location[jsonLocationName] ?? "";

    if (location.containsKey(jsonPending)) {
      pending = location[jsonPending];
    }

    location.remove(jsonLocationName);
    if (location.containsKey(jsonLocationCity)) {
      city = location[jsonLocationCity];
      location.remove(jsonLocationCity);
    }
    if (location.containsKey(jsonLocationCountry)) {
      country = location[jsonLocationCountry];
      location.remove(jsonLocationCountry);
    }
    if (location.containsKey(jsonLocationLongitude) &&
        location.containsKey(jsonLocationLatitude)) {
      mapPosition.longitude = (location[jsonLocationLongitude] as double);
      mapPosition.latitude = (location[jsonLocationLatitude] as double);
    }
    if (location.containsKey(jsonLocationType)) {
      type = (location[jsonLocationType] as Map<dynamic, dynamic>)
          .keys
          .cast<String>()
          .toList();
      location.remove(jsonLocationType);
    }
    // legacy stuff ... can be remove at some point
    if (location.containsKey(jsonLocationColorsForConversion)) {
      gymGradingColors =
          (location[jsonLocationColorsForConversion] as List<dynamic>)
              .map((e) => e.toString())
              .toList();
      gymGradingNames = List.filled(gymGradingColors.length, "");
      location.remove(jsonLocationColorsForConversion);
    }
    if (location.containsKey(jsonLocationGymGrading)) {
      gymGradingColors = [];
      gymGradingNames = [];

      List<Map<String, String>> gymGradingList =
          (location[jsonLocationGymGrading] as List<dynamic>).map((item) {
        return Map<String, String>.from(item);
      }).toList();

      for (Map gymGrading in gymGradingList) {
        gymGradingColors.add(gymGrading[jsonLocationGymGradingColor]);
        gymGradingNames.add(gymGrading[jsonLocationGymGradingName]);
      }
      location.remove(jsonLocationGymGrading);
    }
    if (location.containsKey(jsonLocationGymSpecials)) {
      gymSpecialsColors = [];
      gymSpecialsNames = [];

      List<Map<String, String>> gymSpecialsList =
          (location[jsonLocationGymSpecials] as List<dynamic>).map((item) {
        return Map<String, String>.from(item);
      }).toList();

      for (Map gymSpecials in gymSpecialsList) {
        gymSpecialsColors.add(gymSpecials[jsonLocationGymGradingColor]);
        gymSpecialsNames.add(gymSpecials[jsonLocationGymGradingName]);
      }
    }
    if (location.containsKey(jsonLocationGradingSystem)) {
      climbingGradeSystem = location[jsonLocationGradingSystem];
      location.remove(jsonLocationGradingSystem);
    }
    if (location.containsKey(jsonLocationBoulderingSystem)) {
      boulderingGradeSystem = location[jsonLocationBoulderingSystem];
      location.remove(jsonLocationBoulderingSystem);
    }

    notIngested = location;
  }

  Map<String, dynamic> toJsonFB({
    required bool updateTimeStamp,
  }) {
    Map<String, dynamic> returnMap = {};

    returnMap[jsonLocationName] = name.trim();

    if (pending) returnMap[jsonPending] = pending;

    if (city.isNotEmpty && !type.contains(jsonLocationTypeCrag)) {
      returnMap[jsonLocationCity] = city.trim();
    }
    if (country.isNotEmpty) returnMap[jsonLocationCountry] = country.trim();

    if (mapPosition.isNotEmpty) {
      returnMap[jsonLocationLongitude] = mapPosition.longitude;
      returnMap[jsonLocationLatitude] = mapPosition.latitude;
    }

    if (type.isNotEmpty) {
      Map types = {};
      for (String t in type) {
        types[t] = "true";
      }
      returnMap[jsonLocationType] = types;
    }

    if (gymGradingColors.isNotEmpty &&
        gymGradingColors.length == gymGradingNames.length) {
      returnMap[jsonLocationGymGrading] = List.generate(
        gymGradingColors.length,
        (index) => {
          jsonLocationGymGradingColor: gymGradingColors[index],
          jsonLocationGymGradingName: gymGradingNames[index]
        },
      );
    }
    if (gymSpecialsColors.isNotEmpty &&
        gymSpecialsColors.length == gymSpecialsNames.length) {
      returnMap[jsonLocationGymSpecials] = List.generate(
        gymSpecialsColors.length,
        (index) => {
          jsonLocationGymGradingColor: gymSpecialsColors[index],
          jsonLocationGymGradingName: gymSpecialsNames[index]
        },
      );
    }
    if (climbingGradeSystem.isNotEmpty &&
        type.contains(jsonLocationTypeClimbing)) {
      returnMap[jsonLocationGradingSystem] = climbingGradeSystem;
    }
    if (boulderingGradeSystem.isNotEmpty &&
        type.contains(jsonLocationTypeBoulderingGrades)) {
      returnMap[jsonLocationBoulderingSystem] = boulderingGradeSystem;
    }

    returnMap[jsonLastModifiedFB] =
        updateTimeStamp ? DateTime.now() : lastModified;

    return returnMap;
  }

  Location copyWith(
      {String? name,
      String? id,
      String? city,
      String? country,
      List<String>? type,
      List<String>? gymGradingColors,
      List<String>? gymGradingNames,
      List<String>? gymSpecialsColors,
      List<String>? gymSpecialsNames,
      String? climbingGradeSystem,
      String? boulderingGradeSystem,
      MapPosition? mapPosition,
      DateTime? lastModified,
      bool? public,
      bool? pending,
      bool? previous}) {
    Location newLocation = Location(name ?? this.name);

    newLocation.id = id ?? this.id;
    newLocation.city = city ?? this.city;
    newLocation.country = country ?? this.country;
    newLocation.type = List<String>.from(type ?? this.type);
    newLocation.gymGradingColors =
        List<String>.from(gymGradingColors ?? this.gymGradingColors);
    newLocation.gymGradingNames =
        List<String>.from(gymGradingNames ?? this.gymGradingNames);
    newLocation.gymSpecialsColors =
        List<String>.from(gymSpecialsColors ?? this.gymSpecialsColors);
    newLocation.gymSpecialsNames =
        List<String>.from(gymSpecialsNames ?? this.gymSpecialsNames);
    newLocation.climbingGradeSystem =
        climbingGradeSystem ?? this.climbingGradeSystem;
    newLocation.boulderingGradeSystem =
        boulderingGradeSystem ?? this.boulderingGradeSystem;
    newLocation.lastModified = lastModified ?? this.lastModified;
    newLocation.public = public ?? this.public;
    newLocation.pending = pending ?? this.pending;
    newLocation.previous = previous ?? this.previous;

    if (mapPosition != null) {
      newLocation.mapPosition = mapPosition.copyWith();
    } else {
      newLocation.mapPosition = this.mapPosition.copyWith();
    }

    return newLocation;
  }

  /// True if [other] is the same place. Either the same name, city and
  /// country (the gym moved) or, when both have a position, within
  /// [sameLocationRadius] of each other (the gym was renamed).
  ///
  /// An empty city or country is unknown, not different: older sessions only
  /// saved the name, and must still match the same place saved with a city.
  ///
  /// The `public` flag is an ownership marker, not part of a location's
  /// identity: a gym detected from the public presets (public == true) must
  /// still match the same gym recorded in past sessions, which are always
  /// normalized to user-owned (public == false).
  bool isSameAs(Location other) {
    String normalized(String s) => s.trim().toLowerCase();
    bool sameOrUnknown(String a, String b) =>
        a.trim().isEmpty ||
        b.trim().isEmpty ||
        normalized(a) == normalized(b);
    if (name.trim().isNotEmpty &&
        normalized(name) == normalized(other.name) &&
        sameOrUnknown(city, other.city) &&
        sameOrUnknown(country, other.country)) {
      return true;
    }
    return mapPosition.isNotEmpty &&
        other.mapPosition.isNotEmpty &&
        mapPosition.distanceTo(other.mapPosition) <= sameLocationRadius;
  }

  Location toUser() {
    return copyWith(public: false);
  }

  setFromPlaces(Placemark place) {
    if (name.isEmpty) {
      if (place.subLocality?.isNotEmpty == true) {
        name = place.subLocality!;
      } else if (place.locality?.isNotEmpty == true) {
        name = place.locality!;
      } else {
        name = place.name ?? "";
      }
    }
    if (place.locality?.isNotEmpty == true) {
      city = place.locality!;
    } else {
      city = place.administrativeArea ?? "";
    }
    country = place.country ?? "";
  }
}
