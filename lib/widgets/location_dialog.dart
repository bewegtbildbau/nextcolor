import 'dart:async';
import 'dart:developer';

// import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/config/app_mode.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/models/core_mapposition.dart';
import 'package:nextcolor/models/core_pendinglocation.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/providers/provider_locations.dart';
import 'package:nextcolor/providers/provider_notifications.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/widgets/logo_widget.dart';
import 'package:nextcolor/screens/location_screen.dart';
import 'package:nextcolor/screens/map_screen.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';

import '../constants/constants_json.dart';
import '../providers/provider_events.dart';

class LocationDialog extends StatefulWidget {
  final Session session;
  final bool positionFailed;

  const LocationDialog(this.session, {super.key, this.positionFailed = false});

  @override
  State<LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<LocationDialog> {
  final locationSearchController = TextEditingController();
  bool locationSearchControllerFocus = false;
  Map<String, int> activeLocationSourceIndex = {};

  late final LocationPresets _locationPresets;

  late Future<List<Location>> recentLocations;
  late Future<Map<Location, int>> closeLocations;
  late Future<List<Location>> searchLocations;
  Future<Location>? _currentLocationFuture;
  Future<List<Location>>? _googleGymsFuture;

  LocationPresets locationPresets = LocationPresets();

  bool positionError =
      false; // set true in initState if position was already attempted

  String toSelect = "";

  void addPendingLocation(Location location) async {
    // 1. Check limit
    final limitResult = await context
        .read<AppUser>()
        .checkPublicSubmission(jsonPublicLocationTimestamps);
    if (!mounted) return;
    if (limitResult == PublicSubmissionResult.blocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                "You've reached the weekly limit of $weeklyPublicSubmissionLimit public location suggestions.")),
      );
      return;
    }

    // 2. Check if already exists in public DB
    bool publishDirectly = false;
    if (limitResult == PublicSubmissionResult.direct) {
      final isExisting = await context
          .read<LocationPresets>()
          .isExistingPublicLocationFB(location);
      if (!mounted) return;
      publishDirectly = !isExisting;
    }

    // 3. Show tailored dialog
    final notes =
        await publicSubmissionDialog(context, location.name, publishDirectly);
    if (!mounted || notes == null) return;

    // 4. Record + act
    await context
        .read<AppUser>()
        .recordPublicSubmission(jsonPublicLocationTimestamps);
    if (!mounted) return;

    try {
      final uid = context.read<AppUser>().uid;
      if (publishDirectly) {
        location.public = true;
        final itemId = context.read<LocationPresets>().addLocationFB(location);
        unawaited(EventsProvider.recordFB(
          type: jsonEventTypeDirectPublish,
          uid: uid,
          itemId: itemId,
          itemType: jsonEventItemTypeLocation,
          name: location.name,
          notes: notes,
        ));
        if (mounted) {
          await NotificationsProvider.sendNotification(
            uid: uid,
            type: jsonNotificationStatusApproved,
            message: "Your location '${location.name}' is now public.",
            relatedType: jsonNotificationRelatedTypeLocation,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("${location.name} is now public")),
          );
        }
      } else {
        await context
            .read<LocationPresets>()
            .addPendingLocationFB(PendingLocation(uid, notes, location));
        if (mounted) {
          await NotificationsProvider.sendNotification(
            uid: uid,
            type: jsonNotificationStatusPending,
            message:
                "Your location '${location.name}' has been submitted and is pending review.",
            relatedType: jsonNotificationRelatedTypeLocation,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("${location.name} suggested for review")),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to submit: $e")),
        );
      }
    }
  }

  flagLocation(Location location) async {
    final note = await textInputDialog(
        context,
        TextEditingController(text: ""),
        "Flag '${location.name}' as inappropriate?",
        "Reason (optional)",
        "Flag");
    if (note == null || !mounted) return;
    try {
      await context
          .read<LocationPresets>()
          .addFlagFB(location.id, context.read<AppUser>().uid, note);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Location flagged for review.")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to flag: $e")),
        );
      }
    }
  }

  Future<Location> autoLocation() async {
    Location location = Location("");

    if (widget.session.currentPosition.isEmpty) {
      log("getting position");
      try {
        widget.session.currentPosition =
            await getPosition().timeout(const Duration(seconds: 6));
      } catch (e) {
        setState(() {
          positionError = true;
        });
      }
      log("current position: ${widget.session.currentPosition.latitude.toString()} ${widget.session.currentPosition.longitude.toString()}");
    }

    if (mounted) {
      if (!positionError) {
        //try to fetch a close location
        location = context
            .read<LocationPresets>()
            .getLocationFromPosition(widget.session.currentPosition);

        //try to fetch a place via position

        if (location.name.isEmpty) {
          // no known location close by: keep the detected position so it is
          // carried into the location screen and the session
          location.mapPosition = widget.session.currentPosition.copyWith();

          log("getting place");
          geocoding.Placemark? place;

          // was there for web
          // place = await getPlacemarkFromOpenStreetMap(
          //     widget.session.currentPosition);
          try {
            place = await getPlace(widget.session.currentPosition)
                .timeout(const Duration(seconds: 6));

            if (mounted) {
              log("found place: ${place.toJson().toString()}");
              location.setFromPlaces(place);
            }
          } catch (e) {
            // keep the position-only location; currentLocationCard lets the
            // user name it instead of hiding the card
            log("autoLocation place lookup failed: $e");
          }
        }
      }
    }
    return location;
  }

  Future<List<Location>> getRecentLocations() async {
    log("building recent locations list");
    // provider does not need update because it cannot be change inside menu
    List<Location> locations =
        context.read<Sessions>().getRecentLocations(recentLocationsAmount);
    List<Location> checkedLocations = [];

    for (Location location in locations) {
      if (context.read<AppData>().userSourceSelection == "all") {
        Location publicLoc =
            locationPresets.getLocation(location, public: true);
        Location userLoc = locationPresets.getLocation(location, public: false);
        if (publicLoc.name.isNotEmpty) checkedLocations.add(publicLoc);
        if (userLoc.name.isNotEmpty) checkedLocations.add(userLoc);
        checkedLocations.add(location);
      }
      if (context.read<AppData>().userSourceSelection == "public") {
        Location publicLoc =
            locationPresets.getLocation(location, public: true);
        if (publicLoc.name.isNotEmpty) checkedLocations.add(publicLoc);
      }
      if (context.read<AppData>().userSourceSelection == "user") {
        Location userLoc = locationPresets.getLocation(location, public: false);
        if (userLoc.name.isNotEmpty) checkedLocations.add(userLoc);
      }
    }

    return checkedLocations;
  }

  Future<Map<Location, int>> getAutoOrCloseLocations() async {
    log("building close locations list");

    // wait for position to be set by the shared autoLocation call
    await _currentLocationFuture;

    Map<Location, int> locations = {};

    if (mounted) {
      List<Location> allLocations = [];

      allLocations.addAll(context.read<LocationPresets>().locations);
      allLocations.addAll(context.read<Sessions>().allLocations());
      List<Location> allSources = mergeLocations(allLocations, false);
      List<Location> bestSources = mergeLocations(allLocations, true);

      Map<Location, int> closeByDistance = getCloseLocations(
        bestSources,
        widget.session.currentPosition,
      );

      for (var entry in closeByDistance.entries) {
        Location closeLoc = entry.key;
        int distance = entry.value;
        String closeKey =
            '${closeLoc.name.toLowerCase()}_${closeLoc.city.toLowerCase()}_${closeLoc.country.toLowerCase()}';
        for (Location loc in allSources) {
          String locKey =
              '${loc.name.toLowerCase()}_${loc.city.toLowerCase()}_${loc.country.toLowerCase()}';
          if (closeKey == locKey) {
            locations[loc.copyWith()] = distance;
          }
        }
      }
    }

    return locations;
  }

  /// Gyms Google Maps shows at the current position that don't match any
  /// known location. Only queried when nothing known is close by, so the
  /// Places API isn't hit while the user is at an existing gym.
  Future<List<Location>> getGoogleGymSuggestions() async {
    await _currentLocationFuture;
    final position = widget.session.currentPosition;
    if (!mounted || positionError || position.isEmpty) return [];

    List<Location> known = [
      ...context.read<LocationPresets>().locations,
      ...context.read<Sessions>().allLocations(),
    ];
    bool isClose(Location a, MapPosition b) =>
        a.mapPosition.isNotEmpty &&
        distanceBetween(a.mapPosition, b) < distanceSearchRadius;

    if (known.any((l) => isClose(l, position))) return [];

    final gyms = await getNearbyGymsFromGoogle(position);

    String normalize(String name) => removeDiacritics(name).toLowerCase();
    return gyms
        .where((gym) => !known.any((l) =>
            isClose(l, gym.mapPosition) ||
            normalize(l.name) == normalize(gym.name)))
        .toList();
  }

  Future<void> createGymFromGoogle(Location gym) async {
    try {
      final place =
          await getPlace(gym.mapPosition).timeout(const Duration(seconds: 3));
      gym.setFromPlaces(place);
    } catch (e) {
      log("createGymFromGoogle place error: $e");
    }
    if (!mounted) return;

    final Location? location = await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (context) => LocationScreen(gym, guided: true)),
    );
    if (location == null) return;
    toSelect = location.id;
    _onPresetsChanged();
  }

  Widget googleGymSuggestions() {
    return FutureBuilder<List<Location>>(
      future: _googleGymsFuture,
      builder: (context, snapshot) {
        final gyms = snapshot.data ?? [];
        if (gyms.isEmpty) return const SizedBox.shrink();

        return ExpansionTile(
          title: const Text("Not in Nextcolor yet"),
          initiallyExpanded: true,
          dense: true,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              child: Text(
                  "Google Maps shows a gym here that isn't in Nextcolor yet. Want to add it?"),
            ),
            for (final gym in gyms)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.add_location_alt_rounded),
                  title: Text(gym.name, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                      "${distanceBetween(widget.session.currentPosition, gym.mapPosition).round()} m away"),
                  trailing: FilledButton(
                    onPressed: () => createGymFromGoogle(gym.copyWith()),
                    child: const Text("Add"),
                  ),
                  onTap: () => createGymFromGoogle(gym.copyWith()),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<List<Location>> getSearchLocations() async {
    return getAllLocations(context);
  }

  Widget editLocationButton(
      List<Location> sources, String groupKey, bool isSelected) {
    final activeIndex = activeLocationSourceIndex[groupKey] ?? 0;
    final location = sources[activeIndex.clamp(0, sources.length - 1)];

    List<Widget> iconWidgets = [];
    for (int i = 0; i < sources.length; i++) {
      final isActive = i == activeIndex.clamp(0, sources.length - 1);
      iconWidgets.add(
        GestureDetector(
          onTap: sources.length > 1
              ? () {
                  setState(() {
                    activeLocationSourceIndex[groupKey] = i;
                  });
                }
              : null,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: isActive
                ? BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Icon(
              sourceIcon(
                  public: sources[i].public,
                  previous: sources[i].previous,
                  geo: sources[i].id.isEmpty &&
                      !sources[i].public &&
                      !sources[i].previous),
              color: isActive
                  ? Theme.of(context).colorScheme.onPrimaryContainer
                  : Theme.of(context).colorScheme.onSurface.withAlpha(100),
              size: 18,
            ),
          ),
        ),
      );
      if (i < sources.length - 1) {
        iconWidgets.add(const SizedBox(width: 2));
      }
    }

    return Card(
      child: ListTile(
        onTap: () async {
          final selectedLocation =
              location.id.isNotEmpty ? location.copyWith() : location;
          if (mounted) {
            Navigator.of(context).pop(selectedLocation);
          }
        },
        title: Row(children: [
          ...iconWidgets,
          const SizedBox(width: 5),
          Flexible(child: Text(location.name, overflow: TextOverflow.ellipsis)),
        ]),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            location.type.contains(jsonLocationTypeGym)
                ? Text("Gym in ${location.city}, ${location.country}",
                    overflow: TextOverflow.ellipsis, maxLines: 1)
                : location.type.contains(jsonLocationTypeCrag)
                    ? Text("Crag in ${location.country}",
                        overflow: TextOverflow.ellipsis, maxLines: 1)
                    : Text("${location.city}, ${location.country}",
                        overflow: TextOverflow.ellipsis, maxLines: 1),
          ],
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (location.public && accountMode)
            PopupMenuButton<ListTileTitleAlignment>(
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<ListTileTitleAlignment>>[
                PopupMenuItem<ListTileTitleAlignment>(
                  onTap: () {
                    flagLocation(location);
                  },
                  child: const Text("flag as inappropriate"),
                ),
              ],
            ),
          if (!location.public && !location.previous)
            PopupMenuButton<ListTileTitleAlignment>(
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<ListTileTitleAlignment>>[
                if (accountMode)
                  PopupMenuItem<ListTileTitleAlignment>(
                  onTap: () {
                    addPendingLocation(location);
                  },
                  child: const Text("make public"),
                ),
                PopupMenuItem<ListTileTitleAlignment>(
                  onTap: widget.session.editMode
                      ? () async {
                          Location loc = location.id.isNotEmpty
                              ? location.copyWith()
                              : location;
                          var selectedLocation = await Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (context) => LocationScreen(loc)),
                          );
                          if (selectedLocation != null && mounted) {
                            locationSearchController.text = "";
                            locationSearchControllerFocus = false;
                            // Return it through the dialog so the caller
                            // re-runs autoAddActivities for the new types.
                            Navigator.of(this.context).pop(selectedLocation);
                          }
                        }
                      : null,
                  child: const Text("change"),
                ),
                PopupMenuItem<ListTileTitleAlignment>(
                  onTap: () {
                    context.read<LocationPresets>().removeLocationFB(location);
                    location.id = "";
                  },
                  child: const Text("delete"),
                ),
              ],
            )
        ]),
      ),
    );
  }

  Widget currentLocationCard() {
    return FutureBuilder<Location>(
      future: _currentLocationFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const ExpansionTile(
            title: Text("Current Location"),
            initiallyExpanded: true,
            dense: true,
            children: [
              Padding(
                padding: EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    NextColorLoader(),
                    SizedBox(height: 8),
                    Text("Detecting..."),
                  ],
                ),
              ),
            ],
          );
        }
        if (snapshot.hasData && snapshot.data!.name.isNotEmpty) {
          return ExpansionTile(
            title: const Text("Current Location"),
            initiallyExpanded: true,
            dense: true,
            children: [
              editLocationButton([snapshot.data!],
                  'current_${snapshot.data!.name.toLowerCase()}', false),
            ],
          );
        }
        if (snapshot.hasData && snapshot.data!.mapPosition.isNotEmpty) {
          // address lookup failed: we only know the position, so ask the user
          // to name the place rather than selecting a nameless location
          final position = snapshot.data!.mapPosition;
          return ExpansionTile(
            title: const Text("Current Location"),
            initiallyExpanded: true,
            dense: true,
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.add_location_alt_rounded),
                  title: const Text("Unknown place"),
                  subtitle: Text(
                      "${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)} · tap to name it"),
                  onTap: () async {
                    final Location? location = await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              LocationScreen(snapshot.data!.copyWith())),
                    );
                    if (location == null) return;
                    toSelect = location.id;
                    _onPresetsChanged();
                  },
                ),
              ),
            ],
          );
        }
        return const SizedBox.shrink();
      },
    );
  }

  Widget recentLocationList() {
    return FutureBuilder<List<Location>>(
        future: recentLocations,
        builder:
            (BuildContext context, AsyncSnapshot<List<Location>> snapshot) {
          if (snapshot.hasData) {
            List<Location> locations = snapshot.data!;
            List<Widget> recentWidget = [];

            var grouped = groupBySource<Location>(
              locations,
              (l) => '${l.name}_${l.city}_${l.country}',
              (l) => l.public,
              (l) => l.previous,
            );
            for (var entry in grouped.entries) {
              entry.value.sort((a, b) => locationSourcePriority(a)
                  .compareTo(locationSourcePriority(b)));
              recentWidget.add(editLocationButton(
                  entry.value, 'recent_${entry.key}', false));
            }

            if (recentWidget.isNotEmpty) {
              return ExpansionTile(
                title: const Text("Recent Locations"),
                initiallyExpanded: true,
                dense: true,
                children: recentWidget,
              );
            }
          }
          return Container();
        });
  }

  Widget closeLocationList() {
    return FutureBuilder<Map<Location, int>>(
        future: closeLocations,
        builder:
            (BuildContext context, AsyncSnapshot<Map<Location, int>> snapshot) {
          if (snapshot.hasData) {
            Map<Location, int> locations = snapshot.data!;
            List<Widget> closeWidget = [];

            var grouped = groupBySource<Location>(
              locations.keys.toList(),
              (l) => '${l.name}_${l.city}_${l.country}',
              (l) => l.public,
              (l) => l.previous,
            );
            for (var entry in grouped.entries) {
              entry.value.sort((a, b) => locationSourcePriority(a)
                  .compareTo(locationSourcePriority(b)));
              closeWidget.add(
                  editLocationButton(entry.value, 'close_${entry.key}', false));
            }

            if (closeWidget.isNotEmpty) {
              return ExpansionTile(
                title: const Text("Close Locations"),
                initiallyExpanded: true,
                dense: true,
                children: closeWidget,
              );
            }
          }
          return const ExpansionTile(
            title: Text("Close Locations"),
            initiallyExpanded: true,
            dense: true,
            children: [
              Padding(
                padding: EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    NextColorLoader(),
                    SizedBox(height: 8),
                    Text("Detecting your current location..."),
                  ],
                ),
              ),
            ],
          );
        });
  }

  Widget searchLocationList() {
    return FutureBuilder<List<Location>>(
        future: searchLocations,
        builder:
            (BuildContext context, AsyncSnapshot<List<Location>> snapshot) {
          log("checking search snapshot");
          if (snapshot.hasData) {
            List<Location> locations = snapshot.data!;
            List<Widget> searchWidget = [];

            List<Location> filteredLocations = locations
                .where((location) => removeDiacritics(location.name)
                    .toLowerCase()
                    .contains(removeDiacritics(locationSearchController.text)
                        .toLowerCase()))
                .toList();

            filteredLocations.sort((a, b) => a.name.compareTo(b.name));

            var grouped = groupBySource<Location>(
              filteredLocations,
              (l) => '${l.name}_${l.city}_${l.country}',
              (l) => l.public,
              (l) => l.previous,
            );
            for (var entry in grouped.entries) {
              entry.value.sort((a, b) => locationSourcePriority(a)
                  .compareTo(locationSourcePriority(b)));
              searchWidget.add(editLocationButton(
                  entry.value, 'search_${entry.key}', false));
            }

            if (searchWidget.isNotEmpty) {
              return ExpansionTile(
                title: const Text("Locations"),
                initiallyExpanded: true,
                dense: true,
                children: [...searchWidget],
              );
            }
          }
          return Container();
        });
  }

  void setFocus(bool focus) {
    setState(() {
      log('check');
      locationSearchControllerFocus = focus;
    });
  }

  void _onPresetsChanged() {
    if (!mounted) return;

    if (toSelect.isNotEmpty) {
      final location = locationPresets.getLocation(Location(""), id: toSelect);

      if (location.name.isNotEmpty) {
        setState(() {
          toSelect = "";
        });
        Navigator.of(context).pop(location);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    positionError = widget.positionFailed;
    _locationPresets = context.read<LocationPresets>();
    _locationPresets.addListener(_onPresetsChanged);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LocationPresets>(
      builder: (context, consumerLocations, child) {
        List<Widget> widgets = [];
        locationPresets = consumerLocations;

        searchLocations = getSearchLocations();
        if (!positionError) {
          _currentLocationFuture ??= autoLocation();
          _googleGymsFuture ??= getGoogleGymSuggestions();
          closeLocations = getAutoOrCloseLocations();
        }
        recentLocations = getRecentLocations();

        Widget mapButton = IconButton(
            onPressed: () async {
              Location mapLocation = Location(locationSearchController.text);
              await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          MapScreen(mapLocation, "select location")));
              setState(() {
                Navigator.of(context).pop(mapLocation);
              });
            },
            icon: const Icon(Icons.map_rounded));

        if (!locationSearchControllerFocus) {
          widgets.add(const SizedBox(height: 8));
          if (!positionError) {
            widgets.add(currentLocationCard());
            widgets.add(googleGymSuggestions());
          }
          if (widget.session.location.name != "") {
            widgets.add(ExpansionTile(
              title: const Text("Selected Location"),
              initiallyExpanded: true,
              dense: true,
              children: [
                editLocationButton([
                  widget.session.location
                ], 'selected_${widget.session.location.name.toLowerCase()}_${widget.session.location.city.toLowerCase()}_${widget.session.location.country.toLowerCase()}',
                    true)
              ],
            ));
          }
          if (!positionError) {
            widgets.add(closeLocationList());
          }
          widgets.add(recentLocationList());
        }
        widgets.add(searchLocationList());

        return listDialog(
          "Locations",
          locationSearchController,
          setFocus,
          locationSearchController.text.isNotEmpty
              ? 'Add location: ${locationSearchController.text}'
              : 'Add location',
          () async {
            final name = locationSearchController.text;
            final Location? location = await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) => LocationScreen(Location(name))),
            );
            if (location == null) return;
            toSelect = location.id;
            locationSearchController.text = "";
            locationSearchControllerFocus = false;
            // The presets listener may already have fired before toSelect was
            // set, so check now as well.
            _onPresetsChanged();
          },
          standardList(widgets),
          context,
          setState,
          mapButton: mapButton,
        );
      },
    );
  }

  @override
  void dispose() {
    _locationPresets.removeListener(_onPresetsChanged);
    locationSearchController.dispose();
    super.dispose();
  }
}
