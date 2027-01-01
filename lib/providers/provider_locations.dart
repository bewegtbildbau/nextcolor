import 'dart:async';
import 'dart:convert';

import 'package:nextcolor/data/doc_store.dart';
import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/models/core_mapposition.dart';
import 'package:nextcolor/models/core_pendinglocation.dart';

import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';

import '../utils/file_helper.dart';

class LocationPresets extends ChangeNotifier {
  AppUser user = AppUser();
  bool dataLoading = false;

  List<Location> _locations = [];
  final List<PendingLocation> _pendingLocations = [];

  late DocCollection userLocationsCollection;
  DocCollection publicLocationsCollection =
      backend.collection(firebasePublicLocations);
  DocCollection pendingLocationsCollection =
      backend.collection(firebasePendingLocations);

  List<FlaggedLocation> _flaggedLocations = [];

  StreamSubscription? _userLocationsSubscription;
  StreamSubscription? _publicLocationsSubscription;
  StreamSubscription? _pendingLocationsSubscription;

  LocationPresets();

  // "private"

  Future<List<Location>> _getLocationCollectionFB(
      {required bool public, bool cacheOnly = false}) async {
    List<Location> collectionLocations = [];

    DocCollection collection;

    if (public) {
      collection = publicLocationsCollection;
    } else {
      collection = userLocationsCollection;
    }

    logger.d("locations loading from cache START");

    var fireLocationsSnapshot = await collection.getAll(
        orderBy: jsonLastModifiedFB,
        descending: true,
        source: cacheOnly ? ReadSource.cache : ReadSource.any);

    logger.d("locations loading from cache DONE");

    for (var doc in fireLocationsSnapshot) {
      collectionLocations.add(Location.fromJsonFB(doc.data, importID: doc.id));
    }

    logger.d("${collectionLocations.length} locations added from cache");

    // important to keep ... not saved in jsons anymore
    for (Location location in collectionLocations) {
      location.public = public;
    }

    return collectionLocations;
  }

  // helper methods

  int length() {
    return _locations.length;
  }

  bool isDuplicate(Location location) {
    for (Location searchLocation in _locations) {
      if (searchLocation.name == location.name &&
          searchLocation.country == location.country &&
          searchLocation.city == location.city &&
          (searchLocation.id != location.id)) {
        return true;
      }
    }
    return false;
  }

  bool isSaved(Location location) {
    return _locations.any((l) =>
        l.name == location.name &&
        l.country == location.country &&
        l.city == location.city);
  }

  Future<bool> isDuplicateFB(Location location) async {
    return await getDuplicateLocationFB(location) != null;
  }

  /// Returns true if a location with the same name, country, and city already
  /// exists in the public database. Use this before a direct-publish to check
  /// whether a user location is genuinely new.
  Future<bool> isExistingPublicLocationFB(Location location) async {
    final querySnapshot = await publicLocationsCollection.whereEquals(
        jsonLocationName, location.name.trim());
    for (final doc in querySnapshot) {
      final found = Location.fromJsonFB(doc.data, importID: doc.id);
      if (found.country == location.country && found.city == location.city) {
        return true;
      }
    }
    return false;
  }

  Future<Location?> getDuplicateLocationFB(Location location) async {
    DocCollection collection;

    if (location.public) {
      collection = publicLocationsCollection;
    } else {
      collection = userLocationsCollection;
    }
    var querySnapshot =
        await collection.whereEquals(jsonLocationName, location.name);
    logger.d(
        "${querySnapshot.length} locations firestore reads for duplicate check");

    for (var doc in querySnapshot) {
      Location searchLocation = Location.fromJsonFB(doc.data, importID: doc.id);
      if (searchLocation.country == location.country &&
          searchLocation.city == location.city &&
          (searchLocation.id != location.id)) {
        return searchLocation;
      }
    }

    return null;
  }

  // counts for filter chips
  int get publicLocationCount => _locations.where((l) => l.public).length;

  int get userLocationCount => _locations.where((l) => !l.public).length;

  int get flaggedLocationCount => _flaggedLocations.length;

  List<FlaggedLocation> get flaggedLocations =>
      List.unmodifiable(_flaggedLocations);

  Future<void> loadFlaggedLocationsFB() async {
    final publicLocs =
        _locations.where((l) => l.public && l.id.isNotEmpty).toList();
    final result = <FlaggedLocation>[];
    for (final location in publicLocs) {
      final snap = await publicLocationsCollection
          .subcollection(location.id, firebaseFlags)
          .getAll(orderBy: jsonTimestamp);
      if (snap.isNotEmpty) {
        result.add(FlaggedLocation(location, snap.map((d) => d.data).toList()));
      }
    }
    result.sort((a, b) => b.flagCount.compareTo(a.flagCount));
    _flaggedLocations = result;
    notifyListeners();
  }

  // get, add, remove public and user locations

  List<Location> get locations {
    List<Location> locations = [];
    for (Location location in _locations) {
      locations.add(location.copyWith());
    }
    return locations;
  }

  Location getLocation(Location location, {bool? public, String? id}) {
    if (id != null) {
      if (_locations.any((searchLocation) => searchLocation.id == id)) {
        return _locations
            .firstWhere((searchLocation) => searchLocation.id == id)
            .copyWith();
      } else {
        return Location("");
      }
    }
    public = public ?? location.public;
    bool showWarnings = (location.public == public);
    if (_locations.any((searchLocation) =>
        (searchLocation.name == location.name &&
            searchLocation.city == location.city &&
            searchLocation.country == location.country &&
            searchLocation.public == public))) {
      if (_locations
              .where((searchLocation) =>
                  searchLocation.name == location.name &&
                  searchLocation.city == location.city &&
                  searchLocation.country == location.country &&
                  searchLocation.public == public)
              .length >
          1) {
        if (showWarnings) {
          logger.w(
              'Preset locations has multiple locations named ${location.name}');
        }
      }
      return _locations
          .firstWhere((searchLocation) =>
              searchLocation.name == location.name &&
              searchLocation.city == location.city &&
              searchLocation.country == location.country &&
              searchLocation.public == public)
          .copyWith();
    } else {
      if (showWarnings) {
        logger.w("Location ${location.name} $public not found");
      }
    }
    return Location("");
  }

  /// The nearest location within [distanceSearchRadius] of [mapPosition], or a
  /// nameless one if there is none. At the same distance the first one wins.
  Location getLocationFromPosition(MapPosition? mapPosition) {
    Location? nearest;
    double nearestDistance = distanceSearchRadius.toDouble();

    if (mapPosition != null && mapPosition.isNotEmpty) {
      for (final location in _locations) {
        if (location.mapPosition.isEmpty) continue;
        final distance = distanceBetween(mapPosition, location.mapPosition);
        if (distance < nearestDistance) {
          nearest = location;
          nearestDistance = distance;
        }
      }
    }
    if (nearest == null) {
      logger.d("No location found via position");
      return Location("");
    }
    return nearest.copyWith();
  }

  /// Loads locations from the local cache and, unless [cacheOnly] is set, also
  /// reads from the server. At startup we pass [cacheOnly] so an unreachable
  /// network can never block the UI — [listenToLocations] then streams in any
  /// server changes in the background.
  Future<void> getLocationsFB({bool cacheOnly = false}) async {
    _locations = [];
    logger.d("user locations loading START");
    _locations =
        await _getLocationCollectionFB(public: false, cacheOnly: cacheOnly);
    logger.d("user locations loading DONE");

    logger.d("public locations loading START");
    List<Location> publicLocations =
        await _getLocationCollectionFB(public: true, cacheOnly: cacheOnly);
    logger.d("public locations loading DONE");

    _locations.addAll(publicLocations);

    _locations.sort((a, b) => removeDiacritics(a.name.toLowerCase())
        .compareTo(removeDiacritics(b.name.toLowerCase())));

    notifyListeners();
  }

  String addLocationFB(Location location) {
    logger.d("location ${location.name} add to firebase START");

    DocCollection collection;

    if (location.public) {
      collection = publicLocationsCollection;
    } else {
      collection = userLocationsCollection;
    }

    if (location.name.isNotEmpty &&
        location.country.isNotEmpty &&
        (location.city.isNotEmpty ||
            location.type.contains(jsonLocationTypeCrag))) {
      if (location.id.isEmpty) {
        location.id = collection.newId();
        unawaited(collection
            .set(location.id, location.toJsonFB(updateTimeStamp: true))
            .catchError((error) => logger.e("Failed to sync: $error")));
      } else {
        unawaited(collection
            .set(location.id, location.toJsonFB(updateTimeStamp: true))
            .catchError((error) => logger.e("Failed to sync: $error")));
      }
      logger.d("location ${location.name} add to firebase DONE");
    } else {
      logger.d("location ${location.name} add to firebase NOT DONE");
      // Signal to callers (e.g. direct publish) that nothing was written so
      // they don't record a directPublish event for a location that never
      // made it into the public collection.
      return "";
    }
    return location.id;
  }

  removeLocationFB(Location location) {
    logger.d("location ${location.name} remove from firebase START");
    if (location.id.isNotEmpty) {
      DocCollection collection;

      if (location.public) {
        collection = publicLocationsCollection;
      } else {
        collection = userLocationsCollection;
      }

      unawaited(_deleteLocationWithFlags(collection, location));

      logger.d("location ${location.name} remove from firebase DONE");
    } else {
      logger.d("location ${location.name} remove from firebase NOT DONE");
    }
  }

  Future<void> _deleteLocationWithFlags(
      DocCollection collection, Location location) async {
    if (location.public) {
      final flagsCollection =
          collection.subcollection(location.id, firebaseFlags);
      final flags = await flagsCollection.getAll().catchError((error) {
        logger.e("Failed to load flags for deletion: $error");
        return Future<List<Doc>>.error(error);
      });
      for (final doc in flags) {
        await flagsCollection
            .delete(doc.id)
            .catchError((error) => logger.e("Failed to delete flag: $error"));
      }
    }
    await collection
        .delete(location.id)
        .catchError((error) => logger.e("Delete failed: $error"));
  }

  // pending Locations

  void listenToPendingLocations() {
    _pendingLocationsSubscription?.cancel();

    _pendingLocationsSubscription =
        pendingLocationsCollection.watch().listen((changes) {
      for (var change in changes) {
        try {
          final pendingLocation =
              PendingLocation.fromJsonFB(change.doc.data, change.doc.id);

          switch (change.type) {
            case DocChangeType.added:
            case DocChangeType.modified:
              final index =
                  _pendingLocations.indexWhere((p) => p.id == change.doc.id);
              if (index != -1) {
                _pendingLocations[index] = pendingLocation;
              } else {
                _pendingLocations.add(pendingLocation);
              }
              break;
            case DocChangeType.removed:
              _pendingLocations.removeWhere((p) => p.id == change.doc.id);
              break;
          }
        } catch (e) {
          logger.e("Failed to parse pending location ${change.doc.id}: $e");
        }
      }
      notifyListeners();
    }, onError: (error) {
      logger.e("Pending locations stream error: $error");
    });
  }

  List<PendingLocation> get pendingLocations {
    List<PendingLocation> pendingLocations = [];
    for (PendingLocation pendingLocation in _pendingLocations) {
      pendingLocations.add(pendingLocation.copyWith());
    }
    return pendingLocations;
  }

  Future<void> addPendingLocationFB(PendingLocation pendingLocation) async {
    await pendingLocationsCollection
        .add(pendingLocation.toJsonFB())
        .catchError((error) {
      logger.e("Failed to add pending location: $error");
      throw error;
    });
  }

  changePendingLocationFB(PendingLocation pendingLocation) {
    unawaited(pendingLocationsCollection
        .set(pendingLocation.id, pendingLocation.toJsonFB())
        .catchError(
            (error) => logger.e("Failed to update pending location: $error")));
  }

  Future<void> addFlagFB(String locationId, String uid, String note) async {
    try {
      await publicLocationsCollection
          .subcollection(locationId, firebaseFlags)
          .add({jsonUID: uid, jsonNotes: note, jsonTimestamp: DateTime.now()});
    } catch (e) {
      logger.e("Failed to add location flag: $e");
      rethrow;
    }
  }

  Future<int> getFlagCountFB(String locationId) async {
    final snapshot = await publicLocationsCollection
        .subcollection(locationId, firebaseFlags)
        .getAll();
    return snapshot.length;
  }

  removePendingLocationFB(PendingLocation pendingLocation) {
    logger.d(
        "pending location ${pendingLocation.location.name} remove from firebase START");

    if (pendingLocation.id.isNotEmpty) {
      unawaited(pendingLocationsCollection
          .delete(pendingLocation.id)
          .catchError((error) =>
              logger.e("Failed to delete pending location: $error")));
      logger.d(
          "pending location ${pendingLocation.location.name} remove from firebase DONE");
    } else {
      logger.d(
          "pending location ${pendingLocation.location.name} remove from firebase NOT DONE");
    }
    _pendingLocations.removeWhere((p) => p.id == pendingLocation.id);
    notifyListeners();
  }

  // memory and file handling

  readFileToMemory({String filepath = ""}) async {
    if (filepath.isEmpty) filepath = await path(fileLocations);
    Map locationsMap = await read(filepath);

    logger.d("locations read from file to memory");

    List<Location> locationsList = [];
    locationsMap.forEach((id, map) {
      Map location = jsonDecode(jsonEncode(map));
      location[jsonID] = id;
      locationsList.add(Location.fromJsonFB(location as Map<String, dynamic>));
    });

    logger.d("locations loaded from file to memory: ${locationsList.length}");

    _locations = locationsList;
  }

  addLocationsFB() async {
    for (Location location in _locations) {
      bool duplicate = await isDuplicateFB(location);
      if (!duplicate) {
        addLocationFB(location);
      } else {
        logger.w("location ${location.name} duplicate");
      }
    }
    await getLocationsFB();
  }

  deleteLocationsInMemory() {
    _locations = [];
  }

  /// Adds the locations in an exported locations file that are not known yet
  /// (same id, or same name, city and country as a saved or public location)
  /// and returns how many were added.
  Future<int> readFileToFB({String filepath = ""}) async {
    if (filepath.isEmpty) filepath = await path(fileLocations);
    Map locations = await read(filepath);

    logger.d("read locations from file to firebase START");

    List<Location> locationsList = [];

    locations.forEach((id, map) {
      if (map.runtimeType != String) {
        Map<String, dynamic> location = jsonDecode(jsonEncode(map));
        locationsList.add(Location.fromJsonFB(location, importID: id));
      }
    });

    List<Location> toIngestLocations = [];

    // Older exports also contain the public locations; matching by name, city
    // and country keeps them from being added as the user's own copies.
    bool known(Location location) =>
        _locations.any((l) =>
            l.id == location.id ||
            (l.name == location.name &&
                l.city == location.city &&
                l.country == location.country)) ||
        toIngestLocations.any((l) =>
            l.name == location.name &&
            l.city == location.city &&
            l.country == location.country);

    for (Location location in locationsList) {
      if (!known(location)) {
        toIngestLocations.add(location.copyWith(public: false));
      }
    }

    int added = 0;
    for (Location location in toIngestLocations) {
      if (addLocationFB(location).isNotEmpty) added++;
    }

    logger.d("read locations from file to firebase DONE");
    return added;
  }

  Future<void> writeToFile() async {
    Map temp = {};

    // Only the user's own locations: public ones are shared data, and the
    // file has no field to tell them apart on import.
    for (Location location in _locations.where((l) => !l.public)) {
      temp[location.id] = location.toJsonFB(updateTimeStamp: false);
      temp[location.id].remove(jsonID);
      temp[location.id].remove(jsonLastModifiedFB);
    }

    await writeJson(temp, fileLocations);
  }

  // other

  updateUser(AppUser appUser) async {
    if (!dataLoading && appUser.loggedIn) {
      logger.d("locations updateUser START");

      dataLoading = true;

      try {
        user = appUser;
        userLocationsCollection = backend
            .collection("$firebaseUsers/${appUser.uid}/$firebaseLocations");
        deleteLocationsInMemory();

        await _userLocationsSubscription?.cancel();
        await _publicLocationsSubscription?.cancel();
        _userLocationsSubscription = null;
        _publicLocationsSubscription = null;

        await getLocationsFB(cacheOnly: true);

        listenToLocations();
      } finally {
        dataLoading = false;
        notifyListeners();
      }

      logger.d("locations updateUser DONE");
    }
  }

  void listenToLocations() {
    _userLocationsSubscription?.cancel();
    _publicLocationsSubscription?.cancel();

    _userLocationsSubscription = userLocationsCollection
        .watch(orderBy: jsonLastModifiedFB, descending: true)
        .listen((changes) {
      for (var change in changes) {
        final location =
            Location.fromJsonFB(change.doc.data, importID: change.doc.id);
        location.public = false;

        switch (change.type) {
          case DocChangeType.added:
          case DocChangeType.modified:
            final index = _locations.indexWhere(
                (l) => l.id == location.id && l.public == location.public);
            if (index != -1) {
              _locations[index] = location;
            } else {
              _locations.add(location);
            }
            break;
          case DocChangeType.removed:
            _locations.removeWhere((l) => l.id == location.id && !l.public);
            break;
        }
        logger.d("${location.name} synced from firebase");
      }
      _locations.sort((a, b) => removeDiacritics(a.name.toLowerCase())
          .compareTo(removeDiacritics(b.name.toLowerCase())));
      notifyListeners();
    }, onError: (error) {
      logger.e("User locations stream error: $error");
    });

    _publicLocationsSubscription = publicLocationsCollection
        .watch(orderBy: jsonLastModifiedFB, descending: true)
        .listen((changes) {
      for (var change in changes) {
        final location =
            Location.fromJsonFB(change.doc.data, importID: change.doc.id);
        location.public = true;

        switch (change.type) {
          case DocChangeType.added:
          case DocChangeType.modified:
            final index = _locations.indexWhere(
                (l) => l.id == location.id && l.public == location.public);
            if (index != -1) {
              _locations[index] = location;
            } else {
              _locations.add(location);
            }
            break;
          case DocChangeType.removed:
            _locations.removeWhere((l) => l.id == location.id && l.public);
            break;
        }
        logger.d("${location.name} synced from firebase");
      }
      _locations.sort((a, b) => removeDiacritics(a.name.toLowerCase())
          .compareTo(removeDiacritics(b.name.toLowerCase())));
      notifyListeners();
    }, onError: (error) {
      logger.e("Public locations stream error: $error");
    });
  }

  @override
  void dispose() {
    _userLocationsSubscription?.cancel();
    _publicLocationsSubscription?.cancel();
    _pendingLocationsSubscription?.cancel();
    _userLocationsSubscription = null;
    _publicLocationsSubscription = null;
    _pendingLocationsSubscription = null;
    super.dispose();
  }
}
