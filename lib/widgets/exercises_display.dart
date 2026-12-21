import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/models/core_workout.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/widgets/fields_display.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:provider/provider.dart';

class ExerciseDisplay extends StatefulWidget {
  final Session session;
  final Function refresh;

  const ExerciseDisplay(this.session, this.refresh, {super.key});

  @override
  State<ExerciseDisplay> createState() => _ExerciseDisplayController();
}

class _ExerciseDisplayController extends State<ExerciseDisplay> {
  final searchController = TextEditingController();
  bool searchControllerFocus = false;
  Map<String, int> activeSourceIndex = {};

  void setFocus(bool focus) {
    setState(() {
      searchControllerFocus = focus;
    });
  }

  @override
  Widget build(BuildContext context) => _ExerciseDisplayView(this);

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  bool showExercises() {
    return ((widget.session.focusWorkout.exercises.isNotEmpty ||
            widget.session.editMode)) &&
        ((widget.session.focusActivity.name != "" &&
            widget.session.focusWorkout.name != ""));
  }

  List<Field> exerciseSuggestionFields(BuildContext context) {
    final activities = [
      ...context.read<ActivityPresets>().userActivities,
      ...context.read<Sessions>().allActivities(),
      ...context.read<ActivityPresets>().publicActivities,
    ];
    final fields = <Field>[];
    for (final activity in activities) {
      for (final workout in activity.workouts) {
        for (final exercise in workout.exercises) {
          fields.addAll(exercise.fields);
        }
      }
    }
    return fields;
  }

  addExercise(Exercise? exercise, {String name = ""}) async {
    if (exercise != null) {
      if (exercise.name == "add exercise" && mounted) {
        if (name.isEmpty) {
          final newName = await textInputDialog(
              context,
              TextEditingController(),
              "Add exercise",
              "enter new exercise here",
              "Add");
          if (newName != null) {
            name = newName;
          }
        }
        setState(() {
          if (name.isNotEmpty) {
            widget.session.focusWorkout.exercises.add(Exercise(name));
            widget.session.focusWorkout.getExercise(name).isSelected = true;
            Navigator.of(context).pop();
            setState(() {});
            widget.refresh();
          }
        });
      } else {
        final ex = exercise;
        if (widget.session.focusWorkout.exerciseIsDuplicate(ex.copyWith())) {
          await alertDialogOKCancel(context, "${ex.name} already in list",
              "An exercise with the name ${ex.name} is already in the list.",
              () {
            final replacement = ex.copyWith();
            replacement.isSelected = true;
            widget.session.focusWorkout.removeExercise(replacement.name);
            widget.session.focusWorkout.addExercise(replacement);
            setState(() {});
            widget.refresh();
          }, ok: "Replace");
        } else {
          setState(() {
            widget.session.focusWorkout.addExercise(ex);
            setState(() {});
            widget.refresh();
            Navigator.of(context).pop();
          });
        }
      }
    }
  }

  changeExerciseName(Exercise exercise, Function additionalState) async {
    final newName = await textInputDialog(
        context,
        TextEditingController(text: exercise.name),
        "Change exercise name",
        "enter new exercise name here",
        "Change");

    if (mounted) {
      if (newName != null) {
        if (newName != exercise.name && newName != "") {
          exercise.name = newName;
          setState(() {});
          additionalState(() {});
          widget.refresh();
        }
      }
    }
  }

  removeExercise(Activity activity, Workout workout, Exercise exercise,
      Function additionalState) async {
    widget.session.focusWorkout.removeExercise(exercise.name);
    widget.refresh();
    additionalState(() {});
    setState(() {});
  }

  selectExercise(Exercise exercise, bool selected) {
    exercise.isSelected = selected;
    setState(() {});
    widget.refresh();
  }

  deselectExercise(Exercise exercise, Function additionalState) {
    widget.session.focusWorkout.removeExercise(exercise.name);
    additionalState(() {});
    setState(() {});
    widget.refresh();
  }

  changeExerciseOrder(int oldIndex, int newIndex) {
    setState(() {
      if (oldIndex < newIndex) {
        newIndex -= 1;
      }
      Exercise exercise =
          widget.session.focusWorkout.exercises.removeAt(oldIndex);
      widget.session.focusWorkout.exercises.insert(newIndex, exercise);
    });
    widget.refresh();
  }

  saveWorkoutDefaults(Activity activity, Workout workout) {
    alertDialogOKCancel(context, "Save workout?",
        "This will save all exercises and their fields. All current values will be saved as defaults. To load the workout you can use the star menu to load it.",
        () async {
      await context
          .read<ActivityPresets>()
          .saveDefaultUserWorkout(activity, workout);
      workout.public = false;
      if (mounted) {
        widget.refresh();
        setState(() {});
      }
    }, ok: "Save workout");
  }
}

class _ExerciseDisplayView extends StatelessWidget {
  final _ExerciseDisplayController state;

  const _ExerciseDisplayView(this.state);

  Widget editExerciseDialogButton(
      Activity activity,
      Workout workout,
      List<Exercise> sources,
      String groupKey,
      Function additionalState,
      bool isSelected) {
    final activeIndex = state.activeSourceIndex[groupKey] ?? 0;
    final exercise = sources[activeIndex.clamp(0, sources.length - 1)];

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
              ? state.deselectExercise(exercise, additionalState)
              : state.addExercise(exercise.copyWith());
        },
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...iconWidgets,
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                exercise.name,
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
            Text(exercise.fields.map((f) => "${f.name}: ${f.value}").join(', '),
                overflow: TextOverflow.ellipsis, maxLines: 1)
          ],
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          !exercise.public && !exercise.previous
              ? PopupMenuButton<ListTileTitleAlignment>(
                  itemBuilder: (BuildContext context) =>
                      <PopupMenuEntry<ListTileTitleAlignment>>[
                    PopupMenuItem<ListTileTitleAlignment>(
                      onTap: () =>
                          state.changeExerciseName(exercise, additionalState),
                      child: const Text("change"),
                    ),
                    PopupMenuItem<ListTileTitleAlignment>(
                      onTap: () => state.removeExercise(
                          activity, workout, exercise, additionalState),
                      child: const Text("delete"),
                    ),
                  ],
                )
              : Container()
        ]),
      ),
    );
  }

  Future<Exercise?> editExerciseDialog(BuildContext context) {
    return showDialog<Exercise>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, additionalState) {
            // list of all preset workouts names except the ones in session

            List<Widget> widgets = [];

            List<Widget> tileWidgets = [];
            for (var exercise in state.widget.session.focusWorkout.exercises) {
              tileWidgets.add(editExerciseDialogButton(
                  state.widget.session.focusActivity,
                  state.widget.session.focusWorkout,
                  [exercise],
                  exercise.name.toLowerCase(),
                  additionalState,
                  true));
            }
            if (tileWidgets.isNotEmpty && !state.searchControllerFocus) {
              widgets.add(ExpansionTile(
                title: const Text("displayed exercises"),
                initiallyExpanded: true,
                dense: true,
                children: tileWidgets,
              ));
              widgets.add(const SizedBox(height: 8));
            }

            List<Activity> activities = getAllWorkouts(context);

            List<Exercise> allExercises = [];
            for (Activity activity in activities) {
              for (Workout workout in activity.workouts) {
                allExercises.addAll(workout.exercises);
              }
            }

            allExercises.sort((a, b) => removeDiacritics(a.name.toLowerCase())
                .compareTo(removeDiacritics(b.name.toLowerCase())));

            List<Exercise> filteredAllExercises = allExercises
                .where((exercise) => removeDiacritics(exercise.name)
                    .toLowerCase()
                    .contains(removeDiacritics(state.searchController.text)
                        .toLowerCase()))
                .toList();

            var groupedAll = groupBySource(
              filteredAllExercises,
              (e) {
                List<String> fieldNames = e.fields.map((f) => f.name).toList()
                  ..sort();
                return '${e.name.toLowerCase()}|${fieldNames.join(',')}';
              },
              (e) => e.public,
              (e) => e.previous,
            );

            tileWidgets = [];
            for (var entry in groupedAll.entries) {
              tileWidgets.add(editExerciseDialogButton(
                  state.widget.session.focusActivity,
                  state.widget.session.focusWorkout,
                  entry.value,
                  entry.key,
                  additionalState,
                  false));
            }
            if (tileWidgets.isNotEmpty) {
              widgets.add(ExpansionTile(
                title: const Text("all exercises"),
                initiallyExpanded: true,
                dense: true,
                children: tileWidgets,
              ));
            }

            return listDialog(
              "${state.widget.session.focusWorkout.name} exercises",
              state.searchController,
              state.setFocus,
              state.searchController.text.isNotEmpty
                  ? 'Add exercise: ${state.searchController.text}'
                  : 'Add exercise',
              () {
                state.addExercise(Exercise("add exercise"),
                    name: state.searchController.text);
              },
              standardList(widgets),
              context,
              additionalState,
            );
          },
        );
      },
    );
  }

  Widget exerciseButton(Exercise exercise) {
    return FilterChip(
      selected: exercise.isSelected,
      avatar: exercise.isSelected
          ? null
          : Icon(
              Icons.add,
              color: (Theme.of(state.context).brightness == Brightness.light)
                  ? Colors.black
                  : Colors.white,
            ),
      onSelected: (bool selected) {
        if (state.widget.session.editMode) {
          state.selectExercise(exercise, selected);
        }
      },
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          exercise.previous
              ? const Icon(historyIcon)
              : exercise.public
                  ? const Icon(publicIcon)
                  : state.context.read<ActivityPresets>().isInUserWorkouts(
                          state.widget.session.focusActivity,
                          state.widget.session.focusWorkout,
                          exercise: exercise)
                      ? const Icon(userIconSaved)
                      : const Icon(userIconNotSaved),
          Flexible(
            child: Text(
              exercise.name,
              overflow: TextOverflow.ellipsis,
            ),
          )
        ],
      ),
    );
  }

  List<Widget> buildExerciseList() {
    var exerciseWidgets = <Widget>[];

    exerciseWidgets.add(ReorderableListView(
      scrollDirection: Axis.vertical,
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      onReorder: (int oldIndex, int newIndex) {
        state.changeExerciseOrder(oldIndex, newIndex);
      },
      children: <Widget>[
        for (int index = 0;
            index < state.widget.session.focusWorkout.exercises.length;
            index++)
          ReorderableDragStartListener(
            key: Key(index.toString()),
            index: index,
            enabled: state.widget.session.editMode,
            child: Card(
              child: Column(
                children: [
                  ListTile(
                      title: FieldsDisplay(
                    state.widget.session,
                    state.widget.refresh,
                    state.widget.session.focusWorkout.exercises
                        .elementAt(index),
                    exerciseButton(state.widget.session.focusWorkout.exercises
                        .elementAt(index)),
                    suggestionFields: state.exerciseSuggestionFields,
                  )),
                ],
              ),
            ),
          )
      ],
    ));

    if (state.widget.session.focusWorkout.exercises.isEmpty) {
      exerciseWidgets = [const Text("(add an exercise using the edit button)")];
    }

    return exerciseWidgets;
  }

  @override
  Widget build(BuildContext context) {
    return state.showExercises()
        ? Card(
            child: Column(
            children: [
              ListTile(
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        "Exercises for ${state.widget.session.focusWorkout.name}",
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                    !state.context.read<ActivityPresets>().isInUserWorkouts(
                            state.widget.session.focusActivity,
                            state.widget.session.focusWorkout)
                        ? InkWell(
                            onTap: () {
                              state.widget.session.editMode
                                  ? state.saveWorkoutDefaults(
                                      state.widget.session.focusActivity,
                                      state.widget.session.focusWorkout)
                                  : null;
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: const Icon(userIconNotSaved))
                        : InkWell(
                            onTap: () {
                              alertDialogOK(context, "Default Workout",
                                  "The full star indicates that this workout shows you the exercises and fields like as saved in your defaults. If you change anything you might save the new state as your new default.");
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: const Icon(userIconSaved)),
                    const SizedBox(width: 8),
                    if (state.widget.session.editMode) ...[
                      InkWell(
                          onTap: () async {
                            await editExerciseDialog(state.context);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: const Icon(Icons.playlist_add_outlined)),
                      const SizedBox(width: 8),
                    ],
                    const InfoButton(
                      title: "Exercises",
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Tap an exercise chip to select or deselect."),
                          SizedBox(height: 8),
                          Text.rich(TextSpan(children: [
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Icon(userIconNotSaved, size: 16),
                            ),
                            TextSpan(
                                text:
                                    " saves the current exercises and fields as your defaults."),
                          ])),
                          SizedBox(height: 8),
                          Text.rich(TextSpan(children: [
                            TextSpan(text: "The "),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child:
                                  Icon(Icons.playlist_add_outlined, size: 16),
                            ),
                            TextSpan(
                                text: " button adds or removes exercises."),
                          ])),
                          SizedBox(height: 8),
                          Text(
                              "You can also reorder the exercises via drag and drop."),
                        ],
                      ),
                    ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 10.0,
                    children: buildExerciseList(),
                  ),
                ),
              ),
            ],
          ))
        : Container();
  }
}
