import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_pendinglocation.dart';
import 'package:nextcolor/providers/provider_locations.dart';
import 'package:nextcolor/providers/provider_notifications.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';

import 'package:nextcolor/screens/location_screen.dart';
import 'package:nextcolor/models/core_location.dart';

import '../utils/dialogs.dart';

class LocationListScreen extends StatefulWidget {
  const LocationListScreen({super.key});

  @override
  State<LocationListScreen> createState() => _LocationListController();
}

class _LocationListController extends State<LocationListScreen> {
  String activeFilter = DataType.pending.name;
  final searchController = TextEditingController();

  void updateState() => setState(() {});

  void changeFilter(String filter) {
    setState(() {
      activeFilter = filter;
    });
    if (filter == "flagged") {
      context.read<LocationPresets>().loadFlaggedLocationsFB();
    }
  }

  approvePendingLocation(
      PendingLocation pendingLocation, LocationPresets locations) async {
    pendingLocation.location.public = true;
    pendingLocation.location.pending = false;

    final existingMatches = locations.locations.where((l) =>
        l.public &&
        l.name == pendingLocation.location.name &&
        l.city == pendingLocation.location.city &&
        l.country == pendingLocation.location.country);

    bool approved = false;
    bool isUpdate = false;

    if (existingMatches.isNotEmpty) {
      final existing = existingMatches.first;
      bool confirmed = false;
      await alertDialogOKCancel(
          context,
          "Update ${pendingLocation.location.name}?",
          "A public location with this name already exists. Do you want to overwrite it with the pending version?",
          () {
        confirmed = true;
      });
      if (!mounted) return;
      if (confirmed) {
        pendingLocation.location.id = existing.id;
        context.read<LocationPresets>().addLocationFB(pendingLocation.location);
        context
            .read<LocationPresets>()
            .removePendingLocationFB(pendingLocation);
        approved = true;
        isUpdate = true;
      } else {
        pendingLocation.location.public = false;
        pendingLocation.location.pending = true;
      }
    } else {
      bool confirmed = false;
      await alertDialogOKCancel(
          context,
          "New location ${pendingLocation.location.name}?",
          "Do you want to create the location ${pendingLocation.location.name}?",
          () {
        confirmed = true;
      });
      if (!mounted) return;
      if (confirmed) {
        context.read<LocationPresets>().addLocationFB(pendingLocation.location);
        context
            .read<LocationPresets>()
            .removePendingLocationFB(pendingLocation);
        approved = true;
      } else {
        pendingLocation.location.public = false;
        pendingLocation.location.pending = true;
      }
    }

    if (approved && pendingLocation.uid.isNotEmpty) {
      final name = pendingLocation.location.name;
      await NotificationsProvider.sendNotification(
        uid: pendingLocation.uid,
        type: jsonNotificationStatusApproved,
        message: isUpdate
            ? "Your suggestion to update '$name' has been approved."
            : "Your new location '$name' is now public.",
        relatedId: pendingLocation.location.id,
        relatedType: jsonNotificationRelatedTypeLocation,
      );
    }
  }

  removePendingLocation(PendingLocation pendingLocation) async {
    final reason =
        await rejectWithReasonDialog(context, pendingLocation.location.name);
    if (reason == null) return; // cancelled
    if (!mounted) return;
    context.read<LocationPresets>().removePendingLocationFB(pendingLocation);
    if (pendingLocation.uid.isNotEmpty) {
      await NotificationsProvider.sendNotification(
        uid: pendingLocation.uid,
        type: jsonNotificationStatusRejected,
        message:
            "Your location '${pendingLocation.location.name}' was not approved.",
        relatedId: pendingLocation.location.id,
        relatedType: jsonNotificationRelatedTypeLocation,
        reason: reason,
      );
    }
  }

  openLocationScreen(Location location) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => LocationScreen(location)),
    );
  }

  openPendingLocationScreen(PendingLocation pendingLocation) async {
    final result = await Navigator.push<Location>(
      context,
      MaterialPageRoute(
          builder: (context) => LocationScreen(pendingLocation.location)),
    );
    if (result == null) return;
    pendingLocation.location = result;
    if (mounted) {
      context.read<LocationPresets>().changePendingLocationFB(pendingLocation);
    }
  }

  removeLocation(Location location) {
    alertDialogOKCancel(context, "Delete ${location.name}",
        "Do you want to delete the location ${location.name}?", () {
      context.read<LocationPresets>().removeLocationFB(location);
      Navigator.of(context).pop();
    });
  }

  @override
  void initState() {
    super.initState();
    searchController.addListener(updateState);
    context.read<LocationPresets>().listenToPendingLocations();
  }

  @override
  void dispose() {
    searchController.removeListener(updateState);
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _LocationListView(this);
}

class _LocationListView extends StatelessWidget {
  final _LocationListController state;

  const _LocationListView(this.state);

  Widget _filterAndSearch() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: state.searchController,
            decoration: const InputDecoration(
              hintText: 'Search locations...',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  children: [
                    Consumer<LocationPresets>(
                      builder: (context, loc, _) => FilterChip(
                        label: Text('Public (${loc.publicLocationCount})'),
                        selected: state.activeFilter == DataType.public.name,
                        onSelected: (_) =>
                            state.changeFilter(DataType.public.name),
                      ),
                    ),
                    Consumer<LocationPresets>(
                      builder: (context, loc, _) => FilterChip(
                        label: Text('User (${loc.userLocationCount})'),
                        selected: state.activeFilter == DataType.user.name,
                        onSelected: (_) =>
                            state.changeFilter(DataType.user.name),
                      ),
                    ),
                    Consumer<LocationPresets>(
                      builder: (context, loc, _) => FilterChip(
                        label: Text('Pending (${loc.pendingLocations.length})'),
                        selected: state.activeFilter == DataType.pending.name,
                        onSelected: (_) =>
                            state.changeFilter(DataType.pending.name),
                      ),
                    ),
                    Consumer<LocationPresets>(
                      builder: (context, loc, _) => FilterChip(
                        label: Text('Flagged (${loc.flaggedLocationCount})'),
                        selected: state.activeFilter == "flagged",
                        onSelected: (_) => state.changeFilter("flagged"),
                      ),
                    ),
                  ],
                ),
              ),
              if (state.activeFilter == DataType.pending.name)
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Reload pending',
                  onPressed: () => state.context
                      .read<LocationPresets>()
                      .listenToPendingLocations(),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _locationDiff(
      PendingLocation pendingLocation, LocationPresets locations) {
    final pending = pendingLocation.location;
    final existingMatches = locations.locations.where((l) =>
        l.public &&
        l.name == pending.name &&
        l.city == pending.city &&
        l.country == pending.country);

    if (existingMatches.isEmpty) {
      return Text(
          "${pending.city.isNotEmpty ? '${pending.city}, ' : ''}${pending.country}",
          style: TextStyle(color: Colors.green[700], fontSize: 12));
    }

    final existing = existingMatches.first;
    final diffLines = <Widget>[];

    // type diff
    final pendingTypes = pending.type.toSet();
    final existingTypes = existing.type.toSet();
    final addedTypes = pendingTypes.difference(existingTypes);
    final removedTypes = existingTypes.difference(pendingTypes);
    for (final t in addedTypes) {
      diffLines.add(Text("+ type: $t",
          style: TextStyle(color: Colors.green[700], fontSize: 12)));
    }
    for (final t in removedTypes) {
      diffLines.add(Text("- type: $t",
          style: TextStyle(color: Colors.red[700], fontSize: 12)));
    }

    // grade system diff
    if (pending.climbingGradeSystem != existing.climbingGradeSystem) {
      diffLines.add(Text(
          "climbing: ${existing.climbingGradeSystem} → ${pending.climbingGradeSystem}",
          style: TextStyle(color: Colors.blue[700], fontSize: 12)));
    }
    if (pending.boulderingGradeSystem != existing.boulderingGradeSystem) {
      diffLines.add(Text(
          "bouldering: ${existing.boulderingGradeSystem} → ${pending.boulderingGradeSystem}",
          style: TextStyle(color: Colors.blue[700], fontSize: 12)));
    }

    // gym grading colors diff
    if (pending.gymGradingColors.join(',') !=
        existing.gymGradingColors.join(',')) {
      diffLines.add(Text(
          "grading colors: ${existing.gymGradingColors.length} → ${pending.gymGradingColors.length}",
          style: TextStyle(color: Colors.blue[700], fontSize: 12)));
    }

    if (diffLines.isEmpty) {
      return const Text("No changes detected",
          style: TextStyle(color: Colors.grey, fontSize: 12));
    }

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: diffLines);
  }

  List<Widget> buildPendingLocationList(LocationPresets locations) {
    final search = state.searchController.text.toLowerCase();
    final filtered = locations.pendingLocations
        .where((p) => p.location.name.toLowerCase().contains(search))
        .toList();

    return filtered.map((pendingLocation) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: FilledButton(
                    onPressed: () =>
                        state.openPendingLocationScreen(pendingLocation),
                    child: Text(
                      "${pendingLocation.location.name} · ${pendingLocation.location.city}",
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                        onPressed: () => state.approvePendingLocation(
                            pendingLocation, locations),
                        icon: const Icon(Icons.done_rounded)),
                    IconButton(
                        onPressed: () =>
                            state.removePendingLocation(pendingLocation),
                        icon: const Icon(Icons.clear_rounded)),
                  ],
                )
              ],
            ),
            if (pendingLocation.notes.isNotEmpty)
              Text(pendingLocation.notes,
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            _locationDiff(pendingLocation, locations),
            const Divider(height: 8),
          ],
        ),
      );
    }).toList();
  }

  List<Widget> buildFlaggedLocationList(LocationPresets locations) {
    final flagged = locations.flaggedLocations;
    if (flagged.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.only(top: 24),
          child: Text("No flagged locations.",
              style: TextStyle(color: Colors.grey)),
        )
      ];
    }
    return flagged.map((fl) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: FilledButton(
                    onPressed: () => state.openLocationScreen(fl.location),
                    child: Text(
                      "${fl.location.name} · ${fl.location.city}",
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Text(
                  "${fl.flagCount} flag${fl.flagCount == 1 ? '' : 's'}",
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
            ),
            ...fl.flags.map((f) {
              final note = (f[jsonNotes] as String?) ?? "";
              final ts = f[jsonTimestamp];
              final timeStr = ts is DateTime ? relativeTime(ts) : "";
              return Padding(
                padding: const EdgeInsets.only(left: 8, top: 2),
                child: Text(
                  note.isNotEmpty
                      ? '"$note" — $timeStr'
                      : '(no note) — $timeStr',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              );
            }),
            const Divider(height: 12),
          ],
        ),
      );
    }).toList();
  }

  List<Widget> buildLocationList(LocationPresets locations) {
    final search = state.searchController.text.toLowerCase();
    final isPublicFilter = state.activeFilter == DataType.public.name;
    final filtered = locations.locations
        .where((l) =>
            l.public == isPublicFilter && l.name.toLowerCase().contains(search))
        .toList();

    return filtered.map((location) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: FilledButton(
          onPressed: () => state.openLocationScreen(location),
          onLongPress: () => state.removeLocation(location),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            location.id.isEmpty
                ? const Icon(Icons.place_rounded)
                : location.public
                    ? const Icon(publicIcon)
                    : const Icon(userIconSaved),
            const SizedBox(width: 5),
            Flexible(
                child: Text(location.name, overflow: TextOverflow.ellipsis)),
          ]),
        ),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text("Locations"),
      ),
      body: Consumer<LocationPresets>(builder: (context, locations, child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _filterAndSearch(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (state.activeFilter == DataType.pending.name)
                        ...buildPendingLocationList(locations)
                      else if (state.activeFilter == "flagged")
                        ...buildFlaggedLocationList(locations)
                      else
                        ...buildLocationList(locations)
                    ]),
              ),
            ),
          ],
        );
      }),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.pop(context),
        backgroundColor: Colors.white,
        child: const Icon(Icons.arrow_back),
      ),
    );
  }
}
