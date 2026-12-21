import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_board.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/models/core_workout.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';

class ActivitiesDisplay extends StatefulWidget {
  final Session session;
  final Function refresh;

  const ActivitiesDisplay(this.session, this.refresh, {super.key});

  @override
  State<ActivitiesDisplay> createState() => _ActivitiesDisplayController();
}

class _ActivitiesDisplayController extends State<ActivitiesDisplay> {
  @override
  Widget build(BuildContext context) => _ActivitiesDisplayView(this);

  final activitySearchController = TextEditingController();
  bool activitySearchControllerFocus = false;

  String toSelect = "";
  String nameChange = "";
  Activity nameChangeActivity = Activity("");

  late final ActivityPresets _activityPresets;

  void setFocus(bool focus) {
    setState(() {
      activitySearchControllerFocus = focus;
    });
  }

  bool showActivities() {
    return (widget.session.activities.isNotEmpty || widget.session.editMode);
  }

  void addActivity(Activity? activity, {String name = ""}) async {
    if (activity != null) {
      if (activity.name == "add activity" && mounted) {
        if (name.isEmpty) {
          final newName = await textInputDialog(
              context,
              TextEditingController(text: name),
              "Add activity",
              "enter new activity here",
              "Add");
          if (newName != null) {
            name = newName;
          }
        }
        if (mounted) {
          if (name != "") {
            context.read<ActivityPresets>().addActivityFB(Activity(name));
            toSelect = name;
            // wait for stream to trigger consumer which trigger selectNewActivity
          }
        }
      } else {
        setState(() {
          if (widget.session.activityIsDuplicate(activity)) {
            alertDialogOK(context, "${activity.name} already in list",
                "An activity with the name ${activity.name} is already in the list.");
          } else {
            if (activity.name == jsonActivityTypeBouldering) {
              activity.fillGymGrading(
                  widget.session.location.gymGradingColors.length);
              activity.fillGymSpecials(
                  widget.session.location.gymSpecialsColors.length);
            }
            widget.session.addActivity(activity);
            widget.session.focusActivity =
                widget.session.getActivity(activity.name);

            for (Board board in widget.session.focusActivity.boards) {
              board.isSelected = false;
            }

            for (Workout workout in widget.session.focusActivity.workouts) {
              workout.isSelected = false;
              for (Exercise exercise in workout.exercises) {
                exercise.isSelected = false;
              }
            }
            widget.session.focusActivity.isSelected = true;
            widget.session.focusWorkout = Workout("");
            Navigator.of(context).pop();
            widget.refresh();
          }
        });
      }
    }
  }

  void selectActivity(Activity activity, bool selected) {
    setState(() {
      if (widget.session.editMode) {
        if (widget.session.focusActivity == activity || selected) {
          activity.isSelected = selected;
        }
      }
      if (activity.isSelected && widget.session.focusActivity != activity) {
        widget.session.focusActivity = activity;
        if (widget.session.focusActivity.workouts.length == 1 &&
            (!widget.session.editMode ||
                widget.session.focusActivity.workouts.first.isSelected)) {
          widget.session.focusWorkout =
              widget.session.focusActivity.workouts.first;
        } else {
          widget.session.focusWorkout = Workout("");
        }
      } else {
        widget.session.focusActivity = Activity("");
      }
      widget.refresh();
    });
  }

  removeActivity(Activity activity, additionalState) async {
    if (!activity.public && !activity.previous) {
      context.read<ActivityPresets>().removeActivityFB(activity);
    }
    widget.session.removeActivity(activity.name);
    if (widget.session.focusActivity == activity) {
      widget.session.focusActivity = Activity("");
    }
    widget.refresh();
    additionalState(() {});
  }

  deselectActivity(Activity activity, additionalState) {
    widget.session.removeActivity(activity.name);
    if (widget.session.focusActivity.name == activity.name) {
      widget.session.focusActivity = Activity("");
    }
    widget.refresh();
    additionalState(() {});
  }

  changeActivityName(Activity activity, Function additionalState) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: activity.name),
        "Change activity name",
        "enter new activity name here",
        "Change");

    if (mounted) {
      if (newName != null) {
        if (newName != activity.name && newName != "") {
          if (!activity.public && !activity.previous) {
            context
                .read<ActivityPresets>()
                .changeActivityName(activity, newName);
          }
          // ahhh ... that is not the best way
          // it should reread the FB stuff
          // activity.name = newName;
          nameChange = newName;
          nameChangeActivity = activity;
        }
      }
      widget.refresh();
      additionalState(() {});
    }
  }

  addTopWorkouts(Activity activity) {
    activity.workouts = context
        .read<Sessions>()
        .getTopWorkouts(activity.name, widget.session.location);
    if (activity.name == jsonActivityTypeTrainingBoard) {
      activity.boards =
          context.read<Sessions>().getTopBoards(widget.session.location);
    }
    return activity;
  }

  void _handlePresetsChange() {
    if (!mounted) return;

    if (toSelect.isNotEmpty) {
      Activity newActivity =
          context.read<ActivityPresets>().getActivity(toSelect, false);
      if (newActivity.name.isNotEmpty) {
        toSelect = "";
        widget.session.addActivity(newActivity);
        widget.session.focusActivity = newActivity;
        for (Board board in widget.session.focusActivity.boards) {
          board.isSelected = false;
        }
        for (Workout workout in widget.session.focusActivity.workouts) {
          workout.isSelected = false;
          for (Exercise exercise in workout.exercises) {
            exercise.isSelected = false;
          }
        }
        widget.session.focusActivity.isSelected = true;
      }
    }
    if (nameChange.isNotEmpty && nameChangeActivity.name.isNotEmpty) {
      Activity newActivity =
          context.read<ActivityPresets>().getActivity(nameChange, false);
      if (newActivity.name.isNotEmpty) {
        nameChangeActivity.name = newActivity.name;
        nameChange = "";
        nameChangeActivity = Activity("");
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _activityPresets = context.read<ActivityPresets>();
    _activityPresets.addListener(_handlePresetsChange);
  }

  @override
  void dispose() {
    _activityPresets.removeListener(_handlePresetsChange);
    activitySearchController.dispose();
    super.dispose();
  }
}

class _ActivitiesDisplayView extends StatelessWidget {
  final _ActivitiesDisplayController state;

  const _ActivitiesDisplayView(this.state);

  Widget editActivityButton(List<Activity> sources, String groupKey,
      Function additionalState, bool isSelected) {
    final activity = sources.first;

    List<Widget> iconWidgets = [];
    for (int i = 0; i < sources.length; i++) {
      iconWidgets.add(
        Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(
            sourceIcon(
                public: sources[i].public, previous: sources[i].previous),
            color: Theme.of(state.context).colorScheme.onSurface,
            size: 18,
          ),
        ),
      );
      if (i < sources.length - 1) {
        iconWidgets.add(const SizedBox(width: 2));
      }
    }

    return Card(
      child: ListTile(
        selected: isSelected,
        onTap: () {
          isSelected
              ? state.deselectActivity(activity, additionalState)
              : state.addActivity(state.addTopWorkouts(activity));
        },
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...iconWidgets,
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                activity.name,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                softWrap: false,
              ),
            )
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                sources
                    .expand((s) => s.workouts)
                    .map((w) => w.name)
                    .toSet()
                    .join(', '),
                overflow: TextOverflow.ellipsis,
                maxLines: 1)
          ],
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          !activity.public && !activity.previous
              ? PopupMenuButton<ListTileTitleAlignment>(
                  itemBuilder: (BuildContext context) =>
                      <PopupMenuEntry<ListTileTitleAlignment>>[
                    PopupMenuItem<ListTileTitleAlignment>(
                      onTap: () =>
                          state.changeActivityName(activity, additionalState),
                      child: const Text("change"),
                    ),
                    PopupMenuItem<ListTileTitleAlignment>(
                      onTap: () =>
                          state.removeActivity(activity, additionalState),
                      child: const Text("delete"),
                    ),
                  ],
                )
              : Container()
        ]),
      ),
    );
  }

  Future<Activity?> editActivityDialog(BuildContext context) {
    return showDialog<Activity>(
      context: context,
      builder: (BuildContext context) {
        return Consumer<ActivityPresets>(
          builder: (context, activityPresets, child) {
            return StatefulBuilder(
              builder: (context, additionalState) {
                List<Widget> widgets = [];

                widgets.add(const SizedBox(height: 8));

                List<Widget> displayed = [];

                for (Activity activity in state.widget.session.activities) {
                  displayed.add(editActivityButton([activity],
                      activity.name.toLowerCase(), additionalState, true));
                }

                if (displayed.isNotEmpty &&
                    !state.activitySearchControllerFocus) {
                  widgets.add(ExpansionTile(
                    title: const Text("Displayed activities"),
                    initiallyExpanded: true,
                    dense: true,
                    children: displayed,
                  ));
                }

                List<Widget> activities = [];

                Map<String, List<Activity>> activitiesPerSource =
                    groupAllActivities(context);
                for (var activityPerSource in activitiesPerSource.entries) {
                  if (removeDiacritics(activityPerSource.value.first.name)
                      .toLowerCase()
                      .contains(
                          removeDiacritics(state.activitySearchController.text)
                              .toLowerCase())) {
                    activities.add(editActivityButton(activityPerSource.value,
                        activityPerSource.key, additionalState, false));
                  }
                }

                if (activities.isNotEmpty) {
                  widgets.add(ExpansionTile(
                    title: const Text("Activities"),
                    initiallyExpanded: true,
                    dense: true,
                    children: activities,
                  ));
                }

                return listDialog(
                    "Activities",
                    state.activitySearchController,
                    state.setFocus,
                    state.activitySearchController.text.isNotEmpty
                        ? 'Add activity: ${state.activitySearchController.text}'
                        : 'Add Activity', () {
                  state.addActivity(Activity("add activity"),
                      name: state.activitySearchController.text);
                }, standardList(widgets), context, additionalState);
              },
            );
          },
        );
      },
    );
  }

  Widget activityButton(Activity activity) {
    return FilterChip(
      visualDensity: const VisualDensity(horizontal: 0, vertical: 0),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      selected: activity.isSelected,
      avatar: activity.isSelected
          ? null
          : Icon(
              Icons.add,
              color: (Theme.of(state.context).brightness == Brightness.light)
                  ? Colors.black
                  : Colors.white,
            ),
      onSelected: (bool selected) {
        state.selectActivity(activity, selected);
      },
      selectedColor: (activity == state.widget.session.focusActivity
          ? Theme.of(state.context).brightness == Brightness.light
              ? designFocusColorLight
              : designFocusColorDark
          : Theme.of(state.context).brightness == Brightness.light
              ? designSelectionColorLight
              : designSelectionColorDark),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          activity.previous
              ? const Icon(historyIcon)
              : activity.public
                  ? const Icon(publicIcon)
                  : const Icon(userIconSaved),
          Text(activity.name)
        ],
      ),
    );
  }

  List<Widget> buildActivityList() {
    var activityWidgetList = <Widget>[];

    for (var activity in state.widget.session.activities) {
      activityWidgetList.add(activityButton(activity));
    }

    if (activityWidgetList.isEmpty) {
      activityWidgetList = [
        const Text("(add an activity using the edit button)")
      ];
    }

    return activityWidgetList;
  }

  @override
  Widget build(BuildContext context) {
    return state.showActivities()
        ? Card(
            child: ListTile(
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Activities"),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (state.widget.session.editMode) ...[
                          InkWell(
                              onTap: () async {
                                await editActivityDialog(state.context);
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: const Icon(Icons.playlist_add_outlined)),
                          const SizedBox(width: 8),
                        ],
                        const InfoButton(
                          title: "Activities",
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              InfoRow(
                                  icon: Icons.public_rounded,
                                  text: "Public: community preset"),
                              InfoRow(
                                  icon: Icons.star,
                                  text: "Saved: your personal activity"),
                              InfoRow(
                                  icon: Icons.history_rounded,
                                  text: "Previous: from you past sessions"),
                              SizedBox(height: 8),
                              Text(
                                  "Tap a chip to focus the activity and see its details below."),
                              Text("Tap a focused chip to deselect it."),
                              Text("Only selected activities are saved."),
                              SizedBox(height: 8),
                              Text.rich(TextSpan(children: [
                                TextSpan(text: "The "),
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Icon(Icons.playlist_add_outlined,
                                      size: 16),
                                ),
                                TextSpan(
                                    text:
                                        " button adds or removes activities."),
                              ])),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 10.0,
                    children: buildActivityList(),
                  ),
                )),
          )
        : Container();
  }
}
