import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nextcolor/config/app_mode.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/screens/map_screen.dart';
import 'package:provider/provider.dart';

import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/constants/constants_design.dart';

import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/models/core_pendinglocation.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/providers/provider_locations.dart';
import 'package:nextcolor/providers/provider_events.dart';
import 'package:nextcolor/providers/provider_notifications.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:nextcolor/widgets/logo_widget.dart';

class LocationScreen extends StatefulWidget {
  final Location location;
  final bool editMode;

  /// Shows a step-by-step hint for a gym suggested from Google Maps.
  final bool guided;

  const LocationScreen(this.location,
      {this.editMode = true, this.guided = false, super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenController();
}

class _LocationScreenController extends State<LocationScreen> {
  Location location = Location("");

  final nameController = TextEditingController();
  final cityController = TextEditingController();
  final countryController = TextEditingController();
  final cragController = TextEditingController();
  final sectorController = TextEditingController();

  late ScrollController colorScrollBarController;

  bool mandatoryWarning = false;

  bool saving = false;

  addBoulderingColor(String color, {specials = false}) {
    if (!specials) {
      location.gymGradingColors.add(color);
      location.gymGradingNames.add("");
    } else {
      location.gymSpecialsColors.add(color);
      location.gymSpecialsNames.add("");
    }

    updateState();
  }

  boulderingColorsReorder(int oldIndex, int newIndex, {specials = false}) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }

    if (!specials) {
      String color = location.gymGradingColors.removeAt(oldIndex);
      location.gymGradingColors.insert(newIndex, color);
      String name = location.gymGradingNames.removeAt(oldIndex);
      location.gymGradingNames.insert(newIndex, name);
    } else {
      String color = location.gymSpecialsColors.removeAt(oldIndex);
      location.gymSpecialsColors.insert(newIndex, color);
      String name = location.gymSpecialsNames.removeAt(oldIndex);
      location.gymSpecialsNames.insert(newIndex, name);
    }
    updateState();
  }

  addColorName(int colorIndex, additionalState, {specials = false}) async {
    List<String> names = [];

    if (!specials) {
      names = location.gymGradingNames;
    } else {
      names = location.gymSpecialsNames;
    }

    final newName = await textInputDialog(
        context,
        TextEditingController(text: names[colorIndex]),
        "Grade name",
        "enter name here",
        "Save");

    if (newName != null) {
      names[colorIndex] = newName;
    }

    updateState();
    // not sure why this is needed / but it did not work without it
    additionalState(() {});
  }

  updateState() {
    setState(() {});
  }

  removeBoulderingColor(int colorIndex, {specials = false}) {
    List<String> colors = [];
    List<String> names = [];

    if (!specials) {
      colors = location.gymGradingColors;
      names = location.gymGradingNames;
    } else {
      colors = location.gymSpecialsColors;
      names = location.gymSpecialsNames;
    }

    colors.removeAt(colorIndex);
    names.removeAt(colorIndex);

    updateState();
  }

  openMapScreen() async {
    final updatedLocation = location.copyWith(
        name: nameController.text,
        city: cityController.text,
        country: countryController.text);
    final result = await Navigator.push<Location>(
        context,
        MaterialPageRoute(
            builder: (context) => MapScreen(updatedLocation, "save position")));
    if (result == null) return;
    nameController.text = result.name;
    cityController.text = result.city;
    countryController.text = result.country;
    location.mapPosition = result.mapPosition;
    updateState();
  }

  setLocationTypeCrag(bool value) {
    if (value) {
      location.type.add(jsonLocationTypeCrag);
      if (location.type.contains(jsonLocationTypeGym)) {
        location.type.remove(jsonLocationTypeGym);
      }
    } else {
      location.type.remove(jsonLocationTypeCrag);
    }
    updateState();
  }

  setLocationTypeGym(bool value) {
    if (value) {
      location.type.add(jsonLocationTypeGym);
      if (location.type.contains(jsonLocationTypeCrag)) {
        location.type.remove(jsonLocationTypeCrag);
      }
    } else {
      location.type.remove(jsonLocationTypeGym);
    }
    updateState();
  }

  setLocationTypeGymGrading(bool value) {
    if (value) {
      location.type.add(jsonLocationTypeGymGrading);
    } else {
      location.type.remove(jsonLocationTypeGymGrading);
    }
    updateState();
  }

  setLocationTypeBoulderingGrades(bool value) {
    if (value) {
      location.type.add(jsonLocationTypeBoulderingGrades);
      location.boulderingGradeSystem = boulderingGradingSystems.first;
    } else {
      location.type.remove(jsonLocationTypeBoulderingGrades);
    }
    updateState();
  }

  setLocationBoulderingGrades(String? newValue) {
    location.boulderingGradeSystem = newValue.toString();
    updateState();
  }

  setLocationTypeClimbing(bool value) {
    if (value) {
      location.type.add(jsonLocationTypeClimbing);
      location.climbingGradeSystem = climbingGradingSystems.first;
    } else {
      location.type.remove(jsonLocationTypeClimbing);
    }
    updateState();
  }

  setLocationClimbingGrades(String? newValue) {
    location.climbingGradeSystem = newValue.toString();
    updateState();
  }

  addUserLocationFromPublic() {
    Location newUserLocation = location.copyWith(id: "").toUser();
    String locationID =
        context.read<LocationPresets>().addLocationFB(newUserLocation);
    location = newUserLocation.copyWith(id: locationID);
    updateState();
  }

  bool checkControllers() {
    return (nameController.text.isNotEmpty &&
        countryController.text.isNotEmpty &&
        (cityController.text.isNotEmpty ||
            location.type.contains(jsonLocationTypeCrag)));
  }

  saveLocation() async {
    saving = true;
    updateState();

    log("location ${location.public}");

    if (checkControllers()) {
      location.name = nameController.text;
      if (location.type.contains(jsonLocationTypeCrag)) {
        location.city = "";
      } else {
        location.city = cityController.text;
      }
      location.country = countryController.text;

      if (location.pending) {
        Navigator.pop(context, location);
      } else {
        if (location.public) {
          Location userCopy = location.copyWith(id: "").toUser();
          Location? duplicate = await context
              .read<LocationPresets>()
              .getDuplicateLocationFB(userCopy);
          if (mounted) {
            if (duplicate != null) {
              await alertDialogOKCancel(
                  context,
                  "${location.name} already exists",
                  "A location with the name ${location.name} in ${location.city} ${location.country} already exists in your locations. Do you want to override it?",
                  () {
                Location overrideLocation = userCopy.copyWith(id: duplicate.id);
                context.read<LocationPresets>().addLocationFB(overrideLocation);
                location = overrideLocation;
              }, ok: "Override");
              if (mounted) {
                Navigator.pop(context, location);
              }
            } else {
              await alertDialogOKCancel(
                  context,
                  "Copy of ${location.name}",
                  "${location.name} is a public location. A copy of this location with your changes will be made for you. You can contribute by suggesting these changes to the public.",
                  addUserLocationFromPublic);
              if (mounted) {
                Navigator.pop(context, location);
              }
            }
          }
        } else {
          Location? duplicate = await context
              .read<LocationPresets>()
              .getDuplicateLocationFB(location);

          if (mounted) {
            if (duplicate != null) {
              await alertDialogOKCancel(
                  context,
                  "${location.name} already exists",
                  "A location with the name ${location.name} in ${location.city} ${location.country} already exists. Do you want to override it?",
                  () {
                Location overrideLocation = location.copyWith(id: duplicate.id);
                context.read<LocationPresets>().addLocationFB(overrideLocation);
                location = overrideLocation;
              }, ok: "Override");
              if (mounted) {
                Navigator.pop(context, location);
              }
            } else {
              context.read<LocationPresets>().addLocationFB(location);
              Navigator.pop(context, location);
            }
          }
        }
      }
    } else {
      mandatoryWarning = true;
    }
    saving = false;
    updateState();
  }

  addPendingLocation() async {
    // 0. Sync the current field values into the location. The text fields only
    // call updateState() onChanged, so without this the publish would run
    // against stale/empty name/city/country and addLocationFB would silently
    // skip the write while we still record a directPublish event.
    if (!checkControllers()) {
      mandatoryWarning = true;
      updateState();
      return;
    }
    location.name = nameController.text;
    if (location.type.contains(jsonLocationTypeCrag)) {
      location.city = "";
    } else {
      location.city = cityController.text;
    }
    location.country = countryController.text;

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
        if (itemId.isEmpty) {
          // The write was skipped (missing required fields); don't claim it
          // was published.
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("Couldn't publish ${location.name}")),
            );
          }
          return;
        }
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

  flagLocation() async {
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

  @override
  Widget build(BuildContext context) => _LocationScreenView(this);

  @override
  void initState() {
    if (widget.location.name != "" || widget.location.mapPosition.isNotEmpty) {
      location = widget.location.copyWith();

      nameController.text = location.name;
      cityController.text = location.city;
      countryController.text = location.country;
    }

    colorScrollBarController = ScrollController();

    super.initState();
  }

  @override
  void dispose() {
    nameController.dispose();
    cityController.dispose();
    countryController.dispose();
    cragController.dispose();
    sectorController.dispose();
    // latitudeController.dispose();
    // longitudeController.dispose();

    colorScrollBarController.dispose();

    super.dispose();
  }
}

class _LocationScreenView extends StatelessWidget {
  final _LocationScreenController state;

  const _LocationScreenView(this.state);

  Future<void> boulderingColorsDialog({specials = false}) {
    List<String> colors = [];
    List<String> names = [];

    if (!specials) {
      colors = state.location.gymGradingColors;
      names = state.location.gymGradingNames;
    } else {
      colors = state.location.gymSpecialsColors;
      names = state.location.gymSpecialsNames;
    }

    return showDialog<void>(
      context: state.context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, additionalState) {
            var colorList = <Widget>[];
            for (var i = 0; i < boulderingColors.length; i++) {
              colorList.add(
                FilledButton(
                  onPressed: () {
                    state.addBoulderingColor(boulderingColors[i].toString(),
                        specials: specials);
                    additionalState(() {});
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: stringToColor(boulderingColors[i]),
                  ),
                  child: Text(
                    boulderingColors[i].toString(),
                    style: TextStyle(
                      color: (boulderingColors[i] == "Black")
                          ? Colors.white
                          : Colors.black,
                    ),
                  ),
                ),
              );
            }

            return Dialog(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.85 -
                      MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: GridView.count(
                        shrinkWrap: true,
                        childAspectRatio: 2,
                        padding: const EdgeInsets.all(20),
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        crossAxisCount: 3,
                        children: colorList,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 30.0, right: 30.0),
                      child: SizedBox(
                          height: 72.0,
                          child: Scrollbar(
                              controller: state.colorScrollBarController,
                              thickness: 24,
                              radius: const Radius.circular(10),
                              thumbVisibility: true,
                              child: ReorderableListView(
                                scrollController:
                                    state.colorScrollBarController,
                                scrollDirection: Axis.horizontal,
                                onReorder: (int oldIndex, int newIndex) {
                                  state.boulderingColorsReorder(
                                      oldIndex, newIndex,
                                      specials: specials);
                                  additionalState(() {});
                                },
                                children: <Widget>[
                                  for (int colorIndex = 0;
                                      colorIndex < colors.length;
                                      colorIndex++)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          top: 3.0,
                                          left: 3.0,
                                          right: 3.0,
                                          bottom: 30),
                                      key: Key(colorIndex.toString()),
                                      child: ReorderableDragStartListener(
                                        enabled: true,
                                        index: colorIndex,
                                        child: FilledButton(
                                          onPressed: () async {
                                            state.addColorName(
                                                colorIndex, additionalState,
                                                specials: specials);
                                            additionalState(() {});
                                          },
                                          onLongPress: () {
                                            state.removeBoulderingColor(
                                                colorIndex,
                                                specials: specials);
                                            additionalState(() {});
                                          },
                                          // needs to be draggable
                                          style: FilledButton.styleFrom(
                                            backgroundColor: stringToColor(
                                                colors[colorIndex]),
                                          ),
                                          child: Text(
                                            names[colorIndex].isEmpty
                                                ? "(add name)"
                                                : names[colorIndex],
                                            style: TextStyle(
                                              color: (colors[colorIndex] ==
                                                      "Black")
                                                  ? Colors.white
                                                  : Colors.black,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ))),
                    ),
                    Container(
                      height: 8,
                    ),
                    const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 50, vertical: 4),
                        child: Text(
                            "Drag to reorder, tap to rename, long press to remove.",
                            style: TextStyle(fontSize: 12))),
                    Container(
                      height: 8,
                    ),
                    TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        child: const Text("Done")),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> buildColorList({specials = false}) {
    var colorList = <Widget>[];

    colorList.add(
      Align(
        alignment: Alignment.bottomLeft,
        child: Container(
          padding: const EdgeInsets.all(3),
          child: SizedBox(
            height: 32,
            width: 32,
            child: FilledButton(
              onPressed: state.widget.editMode
                  ? () {
                      boulderingColorsDialog(specials: specials);
                    }
                  : null,
              child: const Icon(Icons.edit_rounded),
            ),
          ),
        ),
      ),
    );

    List<String> colors = [];
    List<String> names = [];

    if (!specials) {
      colors = state.location.gymGradingColors;
      names = state.location.gymGradingNames;
    } else {
      colors = state.location.gymSpecialsColors;
      names = state.location.gymSpecialsNames;
    }

    for (var i = 0; i < colors.length; i++) {
      colorList.add(
        Container(
          padding: const EdgeInsets.all(3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 40),
                child: RotatedBox(
                    quarterTurns: 3,
                    child: Text(names[i], overflow: TextOverflow.ellipsis)),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 32,
                width: 32,
                child: FilledButton(
                  onPressed: () {},
                  onLongPress: () {},
                  style: FilledButton.styleFrom(
                    //padding: EdgeInsets.all(2),
                    //fixedSize: Size(32,32),
                    minimumSize: const Size(32, 32),
                    backgroundColor: stringToColor(colors[i]),
                  ),
                  child: const Text(""),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return colorList;
  }

  Widget guideCard() {
    final theme = Theme.of(state.context);
    Widget step(String number, String text) => Padding(
          padding: const EdgeInsets.only(top: 6.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("$number  ", style: theme.textTheme.bodyMedium),
              Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
            ],
          ),
        );

    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("New gym from Google Maps",
                style: theme.textTheme.titleMedium),
            step("1.",
                "Check the gym name, country and city. It is prefilled from Google Maps."),
            step("2.",
                "Pick how the gym grades its boulders: its own colors (gym grading), a grading system like Font or V."),
            step("3.",
                "Tap \"save location\". Then you can use \"make public\" to share the gym with other climbers."),
          ],
        ),
      ),
    );
  }

  Widget locationForm() {
    return Container(
      padding: const EdgeInsets.only(top: 20.0, left: 20.0, right: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state.widget.guided) ...[
            guideCard(),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: state.location.type.contains(jsonLocationTypeCrag)
                    ? TextFormField(
                        controller: state.nameController,
                        decoration: InputDecoration(
                          icon: const Icon(Icons.nature_rounded),
                          hintText: 'Area name',
                          labelText: 'Area name *',
                          labelStyle: state.mandatoryWarning &&
                                  state.nameController.text.isEmpty
                              ? const TextStyle(color: warningColor)
                              : null,
                        ),
                        enabled: state.widget.editMode,
                        onSaved: (String? value) {},
                        onChanged: (String? value) {
                          state.updateState();
                        },
                        // validator: (String? value) {},
                      )
                    : state.location.type.contains(jsonLocationTypeGym)
                        ? TextFormField(
                            controller: state.nameController,
                            decoration: InputDecoration(
                              icon: const Icon(Icons.home_rounded),
                              hintText: 'Gym name',
                              labelText: 'Gym name *',
                              labelStyle: state.mandatoryWarning &&
                                      state.nameController.text.isEmpty
                                  ? const TextStyle(color: warningColor)
                                  : null,
                            ),
                            enabled: state.widget.editMode,
                            onSaved: (String? value) {},
                            onChanged: (String? value) {
                              state.updateState();
                            },
                            // validator: (String? value) {},
                          )
                        : TextFormField(
                            controller: state.nameController,
                            decoration: InputDecoration(
                              icon: const Icon(Icons.home_rounded),
                              hintText: 'Location name',
                              labelText: 'Location name *',
                              labelStyle: state.mandatoryWarning &&
                                      state.nameController.text.isEmpty
                                  ? const TextStyle(color: warningColor)
                                  : null,
                            ),
                            enabled: state.widget.editMode,
                            onSaved: (String? value) {},
                            onChanged: (String? value) {
                              state.updateState();
                            },
                            // validator: (String? value) {},
                          ),
              ),
            ],
          ),
          Row(
            children: [
              Switch(
                // This bool value toggles the switch.
                value: state.location.type.contains(jsonLocationTypeCrag),
                //activeColor: Colors.red,
                onChanged: state.widget.editMode
                    ? (bool value) {
                        // This is called when the user toggles the switch.
                        state.setLocationTypeCrag(value);
                      }
                    : null,
              ),
              const Text("Crag"),
              const SizedBox(
                width: 30,
              ),
              Switch(
                // This bool value toggles the switch.
                value: state.location.type.contains(jsonLocationTypeGym),
                //activeColor: Colors.red,
                onChanged: state.widget.editMode
                    ? (bool value) {
                        // This is called when the user toggles the switch.
                        state.setLocationTypeGym(value);
                      }
                    : null,
              ),
              const Text("Gym")
            ],
          ),
          Row(
            children: [
              const Padding(
                padding: EdgeInsets.only(right: 16),
                child: Icon(Icons.map_rounded),
              ),
              FilledButton(
                onPressed:
                    state.widget.editMode ? () => state.openMapScreen() : null,
                style: state.widget.editMode ? null : filledButtonNonEditStyle,
                child: Text(state.location.mapPosition.isNotEmpty
                    ? 'change Position'
                    : 'set Position'),
              ),
            ],
          ),
          // Row(children: [
          //   Expanded(
          //     child: Text(state.location.mapPosition.longitude.toString()),
          //   ),
          //   Expanded(
          //     child: Text(state.location.mapPosition.latitude.toString()),
          //   ),
          // ]),
          TextFormField(
            controller: state.countryController,
            decoration: InputDecoration(
              icon: const Icon(Icons.flag_rounded),
              hintText: 'Country name',
              labelText: 'Country name *',
              labelStyle:
                  state.mandatoryWarning && state.countryController.text.isEmpty
                      ? const TextStyle(color: warningColor)
                      : null,
              // labelText: 'Country name',
            ),
            enabled: state.widget.editMode,
            onChanged: (String? value) {
              state.updateState();
            },
            onSaved: (String? value) {},
            // validator: (String? value) {},
          ),
          state.location.type.contains(jsonLocationTypeCrag)
              ? const Column()
              : Column(
                  children: [
                    TextFormField(
                      controller: state.cityController,
                      decoration: InputDecoration(
                        icon: const Icon(Icons.location_city_rounded),
                        hintText: 'City name',
                        labelText: 'City name *',
                        labelStyle: state.mandatoryWarning &&
                                state.cityController.text.isEmpty
                            ? const TextStyle(color: warningColor)
                            : null,
                      ),
                      enabled: state.widget.editMode,
                      onSaved: (String? value) {},
                      onChanged: (String? value) {
                        state.updateState();
                      },
                      // validator: (String? value) {},
                    ),
                  ],
                ),
          Row(
            children: [
              Switch(
                value: state.location.type.contains(jsonLocationTypeGymGrading),
                //activeColor: Colors.red,
                onChanged: state.widget.editMode
                    ? (bool value) {
                        state.setLocationTypeGymGrading(value);
                      }
                    : null,
              ),
              const Text("Bouldering with gym grading")
            ],
          ),
          state.location.type.contains(jsonLocationTypeGymGrading)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Row(
                      children: [
                        Text("Gym grading (easy > hard):"),
                        SizedBox(width: 8),
                        InfoButton(
                          title: "Gym grading colors",
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  "Colors represent your gym's grading system. Harder grades go on the right."),
                              SizedBox(height: 8),
                              Text.rich(TextSpan(children: [
                                TextSpan(text: "Tap "),
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Icon(Icons.edit_rounded, size: 16),
                                ),
                                TextSpan(
                                    text:
                                        " to open the color editor where you can add, rename, reorder, or remove colors."),
                              ])),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      // IntrinsicHeight is expensive
                      child: IntrinsicHeight(
                        child: Row(
                          children: buildColorList(),
                        ),
                      ),
                    ),
                    const Text("Gym specials (not included in gym grading):"),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      // IntrinsicHeight is expensive
                      child: IntrinsicHeight(
                        child: Row(
                          children: buildColorList(specials: true),
                        ),
                      ),
                    ),
                  ],
                )
              : Container(),
          Row(
            children: [
              Switch(
                // This bool value toggles the switch.
                value: state.location.type
                    .contains(jsonLocationTypeBoulderingGrades),
                //activeColor: Colors.red,
                onChanged: state.widget.editMode
                    ? (bool value) {
                        // This is called when the user toggles the switch.
                        state.setLocationTypeBoulderingGrades(value);
                      }
                    : null,
              ),
              const Text("Bouldering with grading system")
            ],
          ),
          state.location.type.contains(jsonLocationTypeBoulderingGrades)
              ? DropdownButton<String>(
                  value: state.location.boulderingGradeSystem,
                  onChanged: state.widget.editMode
                      ? (String? newValue) async {
                          state.setLocationBoulderingGrades(newValue);
                        }
                      : null,
                  items: boulderingGradingSystems.map<DropdownMenuItem<String>>(
                    (String value) {
                      return DropdownMenuItem(
                          value: value,
                          child: Text(value.substring(
                              0, value.length > 15 ? 15 : value.length)));
                    },
                  ).toList(),
                )
              : Container(),
          Row(
            children: [
              Switch(
                // This bool value toggles the switch.
                value: state.location.type.contains(jsonLocationTypeClimbing),
                //activeColor: Colors.red,
                onChanged: state.widget.editMode
                    ? (bool value) {
                        // This is called when the user toggles the switch.
                        state.setLocationTypeClimbing(value);
                      }
                    : null,
              ),
              const Text("Climbing")
            ],
          ),
          state.location.type.contains(jsonLocationTypeClimbing)
              ? DropdownButton<String>(
                  value: state.location.climbingGradeSystem,
                  onChanged: state.widget.editMode
                      ? (String? newValue) async {
                          state.setLocationClimbingGrades(newValue);
                        }
                      : null,
                  items: climbingGradingSystems.map<DropdownMenuItem<String>>(
                    (String value) {
                      return DropdownMenuItem(
                          value: value,
                          child: Text(value.substring(
                              0, value.length > 15 ? 15 : value.length)));
                    },
                  ).toList(),
                )
              : Container(),
          !state.location.public || state.location.pending
              ? const Divider()
              : Container(),
          // !state.location.public &&
          //         !state.location.pending &&
          //         state.widget.editMode
          //     ? Column(
          //         children: [
          //           const Text(
          //               "This is a private Location. You can suggest it as a public Location:"),
          //           FilledButton(
          //               onPressed: () => state.addPendingLocation(),
          //               child: const Row(
          //                 mainAxisSize: MainAxisSize.min,
          //                 children: [
          //                   Icon(publicIcon),
          //                   SizedBox(width: 2),
          //                   Text(
          //                     "make public",
          //                   ),
          //                 ],
          //               )),
          //         ],
          //       )
          //     : Container(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            state.location.previous
                ? const Icon(historyIcon)
                : state.location.public
                    ? const Icon(publicIcon)
                    : state.location.id.isEmpty
                        ? const Icon(geoIcon)
                        : state.context
                                .read<LocationPresets>()
                                .isSaved(state.location)
                            ? const Icon(userIconSaved)
                            : const Icon(userIconNotSaved),
            const SizedBox(width: 5),
            const Text("Location"),
          ],
        ),
        actions: [
          if (!accountMode)
            const SizedBox.shrink()
          else if (state.location.public)
            TextButton(
              onPressed: state.flagLocation,
              child: const Text("flag"),
            )
          else if (!state.location.previous && !state.location.pending)
            TextButton(
              onPressed: state.addPendingLocation,
              child: const Text("make public"),
            ),
        ],
      ),
      body: !state.saving
          ? SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 80.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    locationForm(),
                  ],
                ),
              ),
            )
          : const Center(
              child: NextColorLoader(size: 30, label: "Saving location..."),
            ),
      floatingActionButton: state.widget.editMode && !state.saving
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => !state.saving ? state.saveLocation() : null,
              label: state.location.pending
                  ? const Text("save pending location")
                  : const Text("save location"),
              icon: !state.saving ? const Icon(userIconSaved) : null,
            )
          : null,
    );
  }
}
