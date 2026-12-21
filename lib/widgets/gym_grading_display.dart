import 'package:flutter/material.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';

class GymGradingDisplay extends StatefulWidget {
  final Session session;
  final double scale;

  const GymGradingDisplay(this.session, {this.scale = 1.3, super.key});

  @override
  State<GymGradingDisplay> createState() => _GymGradingDisplayState();
}

class _GymGradingDisplayState extends State<GymGradingDisplay> {
  Widget buildColorList(Session gymGradingSession) {
    var descriptionWidgets = <Widget>[];
    var flashWidgets = <Widget>[];
    var sentWidgets = <Widget>[];
    var attemptWidgets = <Widget>[];

    Widget spacingBox =
        SizedBox(height: 6 * widget.scale, width: 6 * widget.scale);

    Widget separator = Container(
        height: 25 * widget.scale,
        width: 1,
        color: Colors.grey,
        margin: EdgeInsets.symmetric(horizontal: widget.scale * 4));

    Widget separatorEmpty = Container(
        height: 25 * widget.scale,
        width: 1,
        margin: EdgeInsets.symmetric(horizontal: widget.scale * 4));

    // a bit of an awkward workaround of partially using new lists to make display of history work if no values saved

    final boulderingActivity =
        gymGradingSession.getActivity(jsonActivityTypeBouldering);
    List<int> gymGradingFlashes = boulderingActivity.gymGradingFlashes;
    List<int> gymGradingSents = boulderingActivity.gymGradingSents;
    List<int> gymGradingAttempts = boulderingActivity.gymGradingAttempts;

    List<int> gymSpecialsFlashes = boulderingActivity.gymSpecialsFlashes;
    List<int> gymSpecialsSents = boulderingActivity.gymSpecialsSents;
    List<int> gymSpecialsAttempts = boulderingActivity.gymSpecialsAttempts;

    final numGradingColors = gymGradingSession.location.gymGradingColors.length;
    final numSpecialsColors =
        gymGradingSession.location.gymSpecialsColors.length;

    // Ensure lists have the correct length, initializing with 0 if empty
    if (gymGradingFlashes.length != numGradingColors) {
      gymGradingFlashes = List.filled(numGradingColors, 0);
    }

    if (gymGradingSents.length != numGradingColors) {
      gymGradingSents = List.filled(numGradingColors, 0);
    }

    if (gymGradingAttempts.length != numGradingColors) {
      gymGradingAttempts = List.filled(numGradingColors, 0);
    }

    if (gymSpecialsFlashes.length != numSpecialsColors) {
      gymSpecialsFlashes = List.filled(numSpecialsColors, 0);
    }

    if (gymSpecialsSents.length != numSpecialsColors) {
      gymSpecialsSents = List.filled(numSpecialsColors, 0);
    }

    if (gymSpecialsAttempts.length != numSpecialsColors) {
      gymSpecialsAttempts = List.filled(numSpecialsColors, 0);
    }

    final allColors = [
      ...gymGradingSession.location.gymGradingColors,
      ...(gymGradingSession.location.gymSpecialsColors)
    ];
    final allNames = [
      ...gymGradingSession.location.gymGradingNames,
      ...(gymGradingSession.location.gymSpecialsNames)
    ];
    final allFlashes = [...gymGradingFlashes, ...gymSpecialsFlashes];
    final allSents = [...gymGradingSents, ...gymSpecialsSents];
    final allAttempts = [...gymGradingAttempts, ...gymSpecialsAttempts];

    final separatorIndex = numGradingColors;
    final hasSpecials = numSpecialsColors > 0;

    descriptionWidgets.add(SizedBox(
      height: 6 * widget.scale,
      width: 32 * widget.scale,
    ));

    for (var i = 0; i < allNames.length; i++) {
      if (i == separatorIndex && hasSpecials) {
        descriptionWidgets.add(spacingBox);
        descriptionWidgets.add(separatorEmpty);
      }
      descriptionWidgets.add(spacingBox);
      // names sit below the buttons, aligned to the top like in the chart
      descriptionWidgets.add(SizedBox(
        width: 32 * widget.scale,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 45 * widget.scale),
          child: RotatedBox(
              quarterTurns: 3,
              child: Text(allNames[i], overflow: TextOverflow.ellipsis)),
        ),
      ));
    }

    // flashes
    flashWidgets.add(SizedBox(
      height: 32 * widget.scale,
      child: const Icon(Icons.flash_on),
    ));

    for (var i = 0; i < allColors.length; i++) {
      if (i == separatorIndex && hasSpecials) {
        flashWidgets.add(spacingBox);
        flashWidgets.add(separator);
      }
      flashWidgets.add(spacingBox);
      flashWidgets.add(SizedBox(
        height: 32 * widget.scale,
        width: 32 * widget.scale,
        child: FilledButton(
          onPressed: () {
            if (gymGradingSession.editMode) {
              setState(() {
                if (i < separatorIndex) {
                  boulderingActivity.gymGradingFlashes[i]++;
                } else {
                  boulderingActivity.gymSpecialsFlashes[i - separatorIndex]++;
                }
              });
            }
          },
          onLongPress: () {
            if (gymGradingSession.editMode) {
              setState(() {
                if (i < separatorIndex) {
                  if (boulderingActivity.gymGradingFlashes[i] > 0) {
                    boulderingActivity.gymGradingFlashes[i]--;
                  }
                } else {
                  if (boulderingActivity
                          .gymSpecialsFlashes[i - separatorIndex] >
                      0) {
                    boulderingActivity.gymSpecialsFlashes[i - separatorIndex]--;
                  }
                }
              });
            }
          },
          style: FilledButton.styleFrom(
            minimumSize: Size(32 * widget.scale, 32 * widget.scale),
            backgroundColor: stringToColor(allColors[i]),
          ),
          child: Text(
            allFlashes[i] == 0 ? "-" : allFlashes[i].toString(),
            style: TextStyle(
              color: (allColors[i] == "Black") ? Colors.white : Colors.black,
            ),
          ),
        ),
      ));
    }

    // sents
    sentWidgets.add(SizedBox(
      height: 32 * widget.scale,
      child: const Icon(Icons.flash_off),
    ));

    for (var i = 0; i < allColors.length; i++) {
      if (i == separatorIndex && hasSpecials) {
        sentWidgets.add(spacingBox);
        sentWidgets.add(separator);
      }
      sentWidgets.add(spacingBox);
      sentWidgets.add(SizedBox(
        height: 32 * widget.scale,
        width: 32 * widget.scale,
        child: FilledButton(
          onPressed: () {
            if (gymGradingSession.editMode) {
              setState(() {
                if (i < separatorIndex) {
                  boulderingActivity.gymGradingSents[i]++;
                } else {
                  boulderingActivity.gymSpecialsSents[i - separatorIndex]++;
                }
              });
            }
          },
          onLongPress: () {
            if (gymGradingSession.editMode) {
              setState(() {
                if (i < separatorIndex) {
                  if (boulderingActivity.gymGradingSents[i] > 0) {
                    boulderingActivity.gymGradingSents[i]--;
                  }
                } else {
                  if (boulderingActivity.gymSpecialsSents[i - separatorIndex] >
                      0) {
                    boulderingActivity.gymSpecialsSents[i - separatorIndex]--;
                  }
                }
              });
            }
          },
          style: FilledButton.styleFrom(
            minimumSize: Size(32 * widget.scale, 32 * widget.scale),
            backgroundColor:
                multiplyColorSaturation(stringToColor(allColors[i]), 0.66),
          ),
          child: Text(
            allSents[i] == 0 ? "-" : allSents[i].toString(),
            style: TextStyle(
              color: (allColors[i] == "Black") ? Colors.white : Colors.black,
            ),
          ),
        ),
      ));
    }

    // attempts
    attemptWidgets.add(SizedBox(
      height: 32 * widget.scale,
      child: const Icon(Icons.refresh),
    ));

    for (var i = 0; i < allColors.length; i++) {
      if (i == separatorIndex && hasSpecials) {
        attemptWidgets.add(spacingBox);
        attemptWidgets.add(separator);
      }
      attemptWidgets.add(spacingBox);
      attemptWidgets.add(SizedBox(
        height: 32 * widget.scale,
        width: 32 * widget.scale,
        child: FilledButton(
          onPressed: () {
            if (gymGradingSession.editMode) {
              setState(() {
                if (i < separatorIndex) {
                  boulderingActivity.gymGradingAttempts[i]++;
                } else {
                  boulderingActivity.gymSpecialsAttempts[i - separatorIndex]++;
                }
              });
            }
          },
          onLongPress: () {
            if (gymGradingSession.editMode) {
              setState(() {
                if (i < separatorIndex) {
                  if (boulderingActivity.gymGradingAttempts[i] > 0) {
                    boulderingActivity.gymGradingAttempts[i]--;
                  }
                } else {
                  if (boulderingActivity
                          .gymSpecialsAttempts[i - separatorIndex] >
                      0) {
                    boulderingActivity
                        .gymSpecialsAttempts[i - separatorIndex]--;
                  }
                }
              });
            }
          },
          style: FilledButton.styleFrom(
            minimumSize: Size(32 * widget.scale, 32 * widget.scale),
            backgroundColor:
                multiplyColorSaturation(stringToColor(allColors[i]), 0.33),
          ),
          child: Text(
            allAttempts[i] == 0 ? "-" : allAttempts[i].toString(),
            style: TextStyle(
              color: (allColors[i] == "Black") ? Colors.white : Colors.black,
            ),
          ),
        ),
      ));
    }

    return Column(
      children: [
        SizedBox(height: 6 * widget.scale),
        Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: flashWidgets),
        SizedBox(height: 6 * widget.scale),
        Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: sentWidgets),
        SizedBox(height: 6 * widget.scale),
        Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: attemptWidgets),
        if (allNames.any((name) => name.isNotEmpty)) ...[
          SizedBox(height: 6 * widget.scale),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: descriptionWidgets,
          ),
        ],
        SizedBox(
          height: 12 * widget.scale,
        )
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ScrollController scrollController = ScrollController();

    return Scrollbar(
      controller: scrollController,
      thickness: 6 * widget.scale,
      radius: const Radius.circular(10),
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        child: buildColorList(widget.session),
      ),
    );
  }
}
