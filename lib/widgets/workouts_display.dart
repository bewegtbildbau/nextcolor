import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/config/app_mode.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/models/core_pendingactivity.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/models/core_workout.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/providers/provider_appuser.dart';
import 'package:nextcolor/providers/provider_notifications.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:nextcolor/widgets/create_workout_dialog.dart';
import 'package:provider/provider.dart';

class WorkoutsDisplay extends StatefulWidget {
  final Session session;
  final Function refresh;

  const WorkoutsDisplay(this.session, this.refresh, {super.key});

  @override
  State<WorkoutsDisplay> createState() => _WorkoutsDisplayController();
}

class _WorkoutsDisplayController extends State<WorkoutsDisplay> {
  final searchController = TextEditingController();
  bool searchControllerFocus = false;
  Map<String, int> activeSourceIndex = {};

  void setFocus(bool focus) {
    setState(() {
      searchControllerFocus = focus;
    });
  }

  bool showWorkouts() {
    return (widget.session.focusActivity.name != "" &&
        (widget.session.editMode ||
            widget.session.focusActivity.workouts.isNotEmpty));
  }

  flagWorkout(Activity activity, Workout workout) async {
    final note = await textInputDialog(
        context,
        TextEditingController(text: ""),
        "Flag '${workout.name}' as inappropriate?",
        "Reason (optional)",
        "Flag");
    if (note == null || !mounted) return;
    try {
      await context
          .read<ActivityPresets>()
          .addFlagFB(activity.id, context.read<AppUser>().uid, note);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Workout flagged for review.")),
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

  makePublic(Activity activity, Workout workout) async {
    // 1. Check limit
    final limitResult = await context
        .read<AppUser>()
        .checkPublicSubmission(jsonPublicActivityTimestamps);
    if (!mounted) return;
    if (limitResult == PublicSubmissionResult.blocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                "You've reached the weekly limit of $weeklyPublicSubmissionLimit public workout suggestions.")),
      );
      return;
    }

    // 2. Check if already exists in public DB
    bool publishDirectly = false;
    if (limitResult == PublicSubmissionResult.direct) {
      final isExisting = await context
          .read<ActivityPresets>()
          .isExistingPublicWorkoutFB(activity, workout);
      if (!mounted) return;
      publishDirectly = !isExisting;
    }

    // 3. Show tailored dialog
    final note =
        await publicSubmissionDialog(context, workout.name, publishDirectly);
    if (!mounted || note == null) return;

    // 4. Record + act
    await context
        .read<AppUser>()
        .recordPublicSubmission(jsonPublicActivityTimestamps);
    if (!mounted) return;

    try {
      final uid = context.read<AppUser>().uid;
      if (publishDirectly) {
        await context
            .read<ActivityPresets>()
            .publishWorkoutDirectlyFB(activity, workout, uid, note);
        if (mounted) {
          await NotificationsProvider.sendNotification(
            uid: uid,
            type: jsonNotificationStatusApproved,
            message: "Your workout '${workout.name}' is now public.",
            relatedType: jsonNotificationRelatedTypeActivity,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("${workout.name} is now public")),
          );
        }
      } else {
        await context.read<ActivityPresets>().addPendingActivityFB(
            PendingActivity(
                uid,
                note,
                activity.copyWith(
                    fields: [], boards: [], workouts: [workout.copyWith()])));
        if (mounted) {
          await NotificationsProvider.sendNotification(
            uid: uid,
            type: jsonNotificationStatusPending,
            message:
                "Your workout '${workout.name}' has been submitted and is pending review.",
            relatedType: jsonNotificationRelatedTypeActivity,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("${workout.name} suggested for review")),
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

  selectWorkout(Workout workout, bool selected) {
    if (widget.session.editMode) {
      if (widget.session.focusWorkout.name == workout.name || selected) {
        widget.session.focusWorkout.isSelected = selected;
        workout.isSelected = selected;
      }
    }
    if (workout.isSelected &&
        widget.session.focusWorkout.name != workout.name) {
      widget.session.focusWorkout = workout;
    } else {
      widget.session.focusWorkout = Workout("");
    }
    widget.refresh();
    setState(() {});
  }

  addWorkout(Activity activity, Workout workout, Function additionalState,
      {String name = ""}) async {
    if (workout.name == "add workout" && mounted) {
      Navigator.pop(context); // close the editWorkoutDialog

      final newWorkout = await showDialog<Workout>(
        context: context,
        builder: (BuildContext context) {
          return CreateWorkoutDialog(widget.session, initialName: name);
        },
      );
      if (newWorkout != null && mounted) {
        widget.refresh();
        setState(() {});
      }
      return;
    } else {
      if (widget.session.focusActivity.workoutIsNameDuplicate(workout)) {
        await alertDialogOKCancel(context, "${workout.name} already in list",
            "A workout with the name ${workout.name} is already in the list.",
            () {
          workout = workout.copyWith();
          workout.isSelected = true;
          widget.session.focusWorkout = workout;
          widget.session.focusActivity.changeWorkout(workout);
          Navigator.pop(context);
        }, ok: "Replace");
      } else {
        widget.session.focusActivity.addWorkout(workout);
        widget.session.focusActivity
            .getWorkout(workout.name, workout.public)
            .isSelected = true;
        widget.session.focusWorkout = widget.session.focusActivity
            .getWorkout(workout.name, workout.public);
        Navigator.pop(context);
      }
    }
    widget.refresh();
    setState(() {});
    additionalState(() {});
  }

  deselectWorkout(
      Activity activity, Workout workout, Function additionalState) {
    widget.session
        .getActivity(activity.name)
        .removeWorkout(workout.name, workout.public);
    if (widget.session.focusWorkout.name == workout.name) {
      widget.session.focusWorkout = Workout("");
    }
    widget.refresh();
    additionalState(() {});
  }

  changeWorkoutName(
      Activity activity, Workout workout, Function additionalState) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: workout.name),
        "Change workout name",
        "enter new workout name here",
        "Change");

    if (mounted) {
      if (newName != null) {
        if (newName != workout.name && newName != "") {
          if (!workout.public && !workout.previous) {
            // await context
            //     .read<ActivityPresets>()
            //     .changeWorkoutName(activity, workout, newName);
            workout.name = newName;
            widget.refresh();
            additionalState(() {});
            // if (mounted) {
            //   widget.refresh();
            //   additionalState(() {});
            // }
          }
        }
      }
    }
  }

  void duplicateWorkout(
      Activity activity, Workout workout, Function additionalState) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: workout.name),
        "New workout name",
        "enter new workout name here",
        "Change");

    if (mounted) {
      if (newName != null) {
        if (newName != workout.name && newName != "") {
          if (!workout.public && !workout.previous) {
            // todo this might need a new listener
            context
                .read<ActivityPresets>()
                .duplicateWorkout(activity, workout, newName);
            widget.refresh();
            additionalState(() {});
          }
        }
      }
    }
  }

  removeWorkout(
      Activity activity, Workout workout, Function additionalState) async {
    activity.removeWorkout(workout.name, workout.public);
    // if (!workout.public && !workout.previous) {
    //   await context.read<ActivityPresets>().removeWorkout(activity, workout);
    //   if (mounted) {
    //     widget.refresh();
    //     additionalState(() {});
    //   }
    // }
    widget.refresh();
    additionalState(() {});
  }

  @override
  Widget build(BuildContext context) => _WorkoutsDisplayView(this);

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }
}

class _WorkoutsDisplayView extends StatelessWidget {
  final _WorkoutsDisplayController state;

  const _WorkoutsDisplayView(this.state);

  Widget editWorkoutButton(Activity activity, List<Workout> sources,
      String groupKey, bool isSelected, Function additionalState) {
    final activeIndex = state.activeSourceIndex[groupKey] ?? 0;
    final workout = sources[activeIndex.clamp(0, sources.length - 1)];

    List<Widget> iconWidgets = [];
    for (int i = 0; i < sources.length; i++) {
      final isActive = i == activeIndex.clamp(0, sources.length - 1);
      iconWidgets.add(
        GestureDetector(
          onTap: sources.length > 1
              ? () {
                  additionalState(() {
                    state.activeSourceIndex[groupKey] = i;
                  });
                }
              : null,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: isActive
                ? BoxDecoration(
                    color: Theme.of(state.context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Icon(
              sourceIcon(
                  public: sources[i].public, previous: sources[i].previous),
              color: isActive
                  ? Theme.of(state.context).colorScheme.onPrimaryContainer
                  : Theme.of(state.context)
                      .colorScheme
                      .onSurface
                      .withAlpha(100),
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
        selected: isSelected,
        onTap: () {
          isSelected
              ? state.deselectWorkout(activity, workout, additionalState)
              : state.addWorkout(activity, workout, additionalState);
        },
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...iconWidgets,
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                workout.name,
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
            Text(workout.exercises.map((f) => f.name).join(', '),
                overflow: TextOverflow.ellipsis, maxLines: 1)
          ],
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (workout.public && accountMode)
            PopupMenuButton<ListTileTitleAlignment>(
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<ListTileTitleAlignment>>[
                PopupMenuItem<ListTileTitleAlignment>(
                  onTap: () {
                    state.flagWorkout(activity, workout);
                  },
                  child: const Text("flag as inappropriate"),
                ),
              ],
            ),
          if (!workout.public && !workout.previous)
            PopupMenuButton<ListTileTitleAlignment>(
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<ListTileTitleAlignment>>[
                if (accountMode)
                  PopupMenuItem<ListTileTitleAlignment>(
                  onTap: () {
                    state.makePublic(activity, workout);
                  },
                  child: const Text("make public"),
                ),
                PopupMenuItem<ListTileTitleAlignment>(
                  onTap: () => state.changeWorkoutName(
                      activity, workout, additionalState),
                  child: const Text("change name"),
                ),
                PopupMenuItem<ListTileTitleAlignment>(
                  onTap: () => state.duplicateWorkout(
                      activity, workout, additionalState),
                  child: const Text("duplicate"),
                ),
                PopupMenuItem<ListTileTitleAlignment>(
                  onTap: () =>
                      state.removeWorkout(activity, workout, additionalState),
                  child: const Text("delete"),
                ),
              ],
            ),
        ]),
      ),
    );
  }

  Future<void> editWorkoutDialog(BuildContext context) {
    return showDialog<Workout>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, additionalState) {
            List<Widget> widgets = [];

            List<Widget> displayed = [];

            for (var workout in state.widget.session.focusActivity.workouts) {
              displayed.add(editWorkoutButton(
                  state.widget.session.focusActivity,
                  [workout],
                  '${state.widget.session.focusActivity.name.toLowerCase()}_${workout.name.toLowerCase()}',
                  true,
                  additionalState));
            }

            if (displayed.isNotEmpty && !state.searchControllerFocus) {
              widgets.add(ExpansionTile(
                title: const Text("Displayed workouts"),
                initiallyExpanded: true,
                dense: true,
                children: displayed,
              ));
            }

            List<Activity> activities = getAllWorkouts(context);

            // Resolve previous workouts to only latest session's exercises
            List<Session> allSessions = context.read<Sessions>().sessions;
            for (Activity activity in activities) {
              for (int i = 0; i < activity.workouts.length; i++) {
                if (!activity.workouts[i].previous) continue;
                for (var session in allSessions) {
                  bool found = false;
                  for (var sessionActivity in session.activities) {
                    if (sessionActivity.name != activity.name) continue;
                    for (var sessionWorkout in sessionActivity.workouts) {
                      if (sessionWorkout.name == activity.workouts[i].name) {
                        activity.workouts[i] =
                            sessionWorkout.copyWith(previous: true);
                        found = true;
                        break;
                      }
                    }
                    break;
                  }
                  if (found) break;
                }
              }
            }

            for (Activity activity in activities) {
              activity.sortWorkouts();
            }

            List<Widget> workouts = [];

            List<Workout> focusWorkouts = [];
            for (Activity activity in activities) {
              if (activity.name == state.widget.session.focusActivity.name) {
                focusWorkouts.addAll(activity.workouts);
              }
            }
            var groupedWorkouts = groupBySource(focusWorkouts, (w) => w.name,
                (w) => w.public, (w) => w.previous);
            for (var entry in groupedWorkouts.entries) {
              if (removeDiacritics(entry.value.first.name)
                  .toLowerCase()
                  .contains(removeDiacritics(state.searchController.text)
                      .toLowerCase())) {
                workouts.add(editWorkoutButton(
                    state.widget.session.focusActivity,
                    entry.value,
                    '${state.widget.session.focusActivity.name.toLowerCase()}_${entry.key}',
                    false,
                    additionalState));
              }
            }

            if (workouts.isNotEmpty) {
              widgets.add(ExpansionTile(
                title:
                    Text("${state.widget.session.focusActivity.name} workouts"),
                initiallyExpanded: true,
                dense: true,
                children: workouts,
              ));
            }

            widgets.add(const SizedBox(height: 8));

            List<Widget> allWorkouts = [];

            for (Activity activity in activities) {
              List<Workout> filteredWorkouts = activity.workouts
                  .where((workout) => removeDiacritics(workout.name)
                      .toLowerCase()
                      .contains(removeDiacritics(state.searchController.text)
                          .toLowerCase()))
                  .toList();
              var groupedAll = groupBySource(filteredWorkouts, (w) => w.name,
                  (w) => w.public, (w) => w.previous);

              if (groupedAll.isNotEmpty) {
                allWorkouts.add(Container(
                    padding: const EdgeInsets.only(right: 20.0, left: 20.0),
                    child: Text(activity.name)));
              }

              for (var entry in groupedAll.entries) {
                allWorkouts.add(editWorkoutButton(
                    activity,
                    entry.value,
                    '${activity.name.toLowerCase()}_${entry.key}',
                    false,
                    additionalState));
              }
            }

            if (allWorkouts.isNotEmpty) {
              widgets.add(ExpansionTile(
                title: const Text("workouts from other activities"),
                initiallyExpanded: true,
                dense: true,
                children: allWorkouts,
              ));
            }

            return listDialog(
                "${state.widget.session.focusActivity.name} workouts",
                state.searchController,
                state.setFocus,
                state.searchController.text.isNotEmpty
                    ? 'Add workout: ${state.searchController.text}'
                    : 'Add workout', () {
              state.addWorkout(state.widget.session.focusActivity,
                  Workout("add workout"), additionalState,
                  name: state.searchController.text);
            }, standardList(widgets), context, additionalState);
          },
        );
      },
    );
  }

  Widget workoutButton(Workout workout) {
    return Row(
      children: [
        FilterChip(
          visualDensity: const VisualDensity(horizontal: 0, vertical: 0),
          labelPadding: const EdgeInsets.symmetric(horizontal: 2),
          selected: workout.isSelected,
          avatar: workout.isSelected
              ? null
              : Icon(
                  Icons.add,
                  color:
                      (Theme.of(state.context).brightness == Brightness.light)
                          ? Colors.black
                          : Colors.white,
                ),
          onSelected: (bool selected) {
            state.selectWorkout(workout, selected);
          },
          selectedColor: (workout.name == state.widget.session.focusWorkout.name
              ? Theme.of(state.context).brightness == Brightness.light
                  ? designFocusColorLight
                  : designFocusColorDark
              : Theme.of(state.context).brightness == Brightness.light
                  ? designSelectionColorLight
                  : designSelectionColorDark),
          label: Row(mainAxisSize: MainAxisSize.min, children: [
            workout.previous
                ? const Icon(historyIcon)
                : workout.public
                    ? const Icon(publicIcon)
                    : state.context.read<ActivityPresets>().isInUserWorkouts(
                            state.widget.session.focusActivity, workout)
                        ? const Icon(userIconSaved)
                        : const Icon(userIconNotSaved),
            Text(workout.name)
          ]),
        ),
        // const SizedBox(
        //   width: 6,
        // ),
        // !state.context
        //         .read<ActivityPresets>()
        //         .isInWorkout(state.widget.session.focusActivity, workout)
        //     ? FilledButton(
        //         style: FilledButton.styleFrom(
        //           minimumSize: Size(42, 42),
        //           tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        //         ),
        //         onPressed: () {
        //           log("test");
        //         },
        //         child: const Icon(userIconSaved))
        //     : Container(),
      ],
    );
  }

  List<Widget> buildWorkoutList() {
    var workoutList = <Widget>[];
    for (var workout in state.widget.session.focusActivity.workouts) {
      workoutList.add(workoutButton(workout));
    }

    if (workoutList.isEmpty) {
      workoutList = [const Text("(add a workout using the edit button)")];
    }

    return workoutList;
  }

  @override
  Widget build(BuildContext context) {
    return state.showWorkouts()
        ? Card(
            child: ListTile(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Workouts for ${state.widget.session.focusActivity.name}"),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (state.widget.session.editMode) ...[
                      InkWell(
                          onTap: () {
                            editWorkoutDialog(context);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: const Icon(Icons.playlist_add_outlined)),
                      const SizedBox(width: 8),
                    ],
                    const InfoButton(
                      title: "Workouts",
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              "Tap a chip to focus the workout and see its details below."),
                          Text("Tap a focused chip to deselect it."),
                          Text("Only selected workouts are saved."),
                          SizedBox(height: 8),
                          Text.rich(TextSpan(children: [
                            TextSpan(text: "The "),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child:
                                  Icon(Icons.playlist_add_outlined, size: 16),
                            ),
                            TextSpan(text: " button adds or removes workouts."),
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
                children: buildWorkoutList(),
              ),
            ),
          ))
        : Container();
  }
}
