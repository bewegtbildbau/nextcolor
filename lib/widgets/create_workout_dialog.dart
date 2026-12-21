import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/models/core_exercise.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/models/core_workout.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';
import 'package:nextcolor/widgets/time_form_field.dart';

class CreateWorkoutDialog extends StatefulWidget {
  final Session session;
  final String initialName;

  const CreateWorkoutDialog(this.session, {this.initialName = "", super.key});

  @override
  State<CreateWorkoutDialog> createState() => _CreateWorkoutDialogState();
}

class _CreateWorkoutDialogState extends State<CreateWorkoutDialog> {
  final workoutNameController = TextEditingController();
  final searchController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final dialogs = Dialogs();

  List<Exercise> exercises = [];
  bool saveAsPreset = true;
  bool searchControllerFocus = false;
  Map<String, int> activeSourceIndex = {};

  void setFocus(bool focus) {
    searchControllerFocus = focus;
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialName.isNotEmpty) {
      workoutNameController.text = widget.initialName;
    }
  }

  @override
  void dispose() {
    workoutNameController.dispose();
    searchController.dispose();
    dialogs.dispose();
    super.dispose();
  }

  // --- Exercise picker dialog ---

  Future<void> addExercise() async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, additionalState) {
            List<Widget> widgets = [];

            // Displayed exercises section
            if (exercises.isNotEmpty && !searchControllerFocus) {
              widgets.add(ExpansionTile(
                title: const Text("displayed exercises"),
                initiallyExpanded: true,
                dense: true,
                children: exercises
                    .map((ex) => Card(
                          child: ListTile(
                            selected: true,
                            onTap: () {
                              setState(() {
                                exercises.remove(ex);
                              });
                              additionalState(() {});
                            },
                            title: Text(
                              ex.name,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              softWrap: false,
                            ),
                            subtitle: ex.fields.isNotEmpty
                                ? Text(
                                    ex.fields
                                        .map((f) => "${f.name}: ${f.value}")
                                        .join(', '),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1)
                                : null,
                          ),
                        ))
                    .toList(),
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

            List<Exercise> filteredExercises = allExercises
                .where((exercise) => removeDiacritics(exercise.name)
                    .toLowerCase()
                    .contains(
                        removeDiacritics(searchController.text).toLowerCase()))
                .toList();

            var groupedAll = groupBySource(
              filteredExercises,
              (e) {
                List<String> fieldNames = e.fields.map((f) => f.name).toList()
                  ..sort();
                return '${e.name.toLowerCase()}|${fieldNames.join(',')}';
              },
              (e) => e.public,
              (e) => e.previous,
            );

            List<Widget> tileWidgets = [];
            for (var entry in groupedAll.entries) {
              tileWidgets.add(_exercisePickerButton(
                  entry.value, entry.key, additionalState));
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
                "Add exercise",
                searchController,
                setFocus,
                searchController.text.isNotEmpty
                    ? 'Add exercise: ${searchController.text}'
                    : 'Add exercise', () async {
              final navigator = Navigator.of(context);
              String name = searchController.text;
              if (name.isEmpty) {
                final newName = await textInputDialog(
                  context,
                  TextEditingController(),
                  "Add exercise",
                  "enter exercise name",
                  "Add",
                );
                if (newName != null) {
                  name = newName;
                }
              }
              if (name.isNotEmpty) {
                if (exercises.any((e) => e.name == name)) {
                  if (mounted) {
                    await alertDialogOK(this.context, "Duplicate",
                        "An exercise named '$name' already exists.");
                  }
                } else {
                  setState(() {
                    exercises.add(Exercise(name));
                  });
                  navigator.pop();
                }
              }
            }, standardList(widgets), context, additionalState);
          },
        );
      },
    );
    searchController.clear();
    searchControllerFocus = false;
  }

  Widget _exercisePickerButton(
      List<Exercise> sources, String groupKey, Function additionalState) {
    final activeIndex = activeSourceIndex[groupKey] ?? 0;
    final exercise = sources[activeIndex.clamp(0, sources.length - 1)];

    List<Widget> iconWidgets = [];
    for (int i = 0; i < sources.length; i++) {
      final isActive = i == activeIndex.clamp(0, sources.length - 1);
      iconWidgets.add(
        GestureDetector(
          onTap: sources.length > 1
              ? () {
                  additionalState(() {
                    activeSourceIndex[groupKey] = i;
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
                  public: sources[i].public, previous: sources[i].previous),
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
        onTap: () {
          if (exercises.any((e) => e.name == exercise.name)) {
            alertDialogOK(context, "Duplicate",
                "An exercise named '${exercise.name}' already exists.");
          } else {
            final pending = Exercise(exercise.name);
            for (var field in exercise.fields) {
              pending.fields.add(field.toUser());
            }
            setState(() {
              exercises.add(pending);
            });
            Navigator.of(context).pop();
          }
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
        subtitle: exercise.fields.isNotEmpty
            ? Text(
                exercise.fields.map((f) => "${f.name}: ${f.value}").join(', '),
                overflow: TextOverflow.ellipsis,
                maxLines: 1)
            : null,
      ),
    );
  }

  // --- Field picker dialog ---

  List<Activity> _allSourceActivities() {
    return [
      ...context.read<ActivityPresets>().userActivities,
      ...context.read<Sessions>().allActivities(),
      ...context.read<ActivityPresets>().publicActivities,
    ];
  }

  Future<FieldType?> _showTypeSelectionDialog(
      BuildContext context, List<FieldType> types) {
    types.sort((a, b) => a.name.compareTo(b.name));
    if (types.length > 5) types = types.sublist(0, 5);
    return showDialog<FieldType>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Select type"),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: types
                  .map((type) => Card(
                        child: ListTile(
                          title: Text(type.name),
                          onTap: () => Navigator.of(context).pop(type),
                        ),
                      ))
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel"),
            ),
          ],
        );
      },
    );
  }

  Future<String?> _showValueSelectionDialog(
      BuildContext context,
      String fieldName,
      FieldType fieldType,
      List<MapEntry<String, int>> frequentValues) {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    if (fieldType == FieldType.Number) {
      frequentValues.sort((a, b) {
        final na = double.tryParse(a.key);
        final nb = double.tryParse(b.key);
        if (na != null && nb != null) return na.compareTo(nb);
        return a.key.compareTo(b.key);
      });
    } else {
      frequentValues.sort((a, b) => a.key.compareTo(b.key));
    }
    if (frequentValues.length > 5) {
      frequentValues = frequentValues.sublist(0, 5);
    }

    return showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("$fieldName value"),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...frequentValues.map((entry) => Card(
                        child: ListTile(
                          title: Text(entry.key),
                          onTap: () => Navigator.of(context).pop(
                              fieldType == FieldType.Time
                                  ? Field.normalizeTime(entry.key) ?? entry.key
                                  : entry.key),
                        ),
                      )),
                  const SizedBox(height: 8),
                  Form(
                    key: formKey,
                    child: fieldType == FieldType.Number
                        ? TextFormField(
                            autofocus: frequentValues.isEmpty,
                            controller: controller,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true, signed: true),
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              labelText: "number",
                              isDense: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'^-?[0-9]*\.?[0-9]*')),
                            ],
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a number';
                              }
                              if (double.tryParse(value) == null) {
                                return 'Invalid number';
                              }
                              return null;
                            },
                          )
                        : fieldType == FieldType.Time
                            ? TimeFormField(
                                controller: controller,
                                autofocus: frequentValues.isEmpty)
                            : TextFormField(
                                autofocus: frequentValues.isEmpty,
                                controller: controller,
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                  labelText: "text",
                                  isDense: true,
                                ),
                              ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(context).pop(fieldType == FieldType.Time
                      ? Field.normalizeTime(controller.text)
                      : controller.text);
                }
              },
              child: const Text("Add"),
            ),
          ],
        );
      },
    );
  }

  Future<void> addField(Exercise exercise) async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, additionalState) {
            List<Widget> widgets = [];

            // Displayed fields section
            if (exercise.fields.isNotEmpty && !searchControllerFocus) {
              widgets.add(ExpansionTile(
                title: const Text("displayed fields"),
                initiallyExpanded: true,
                dense: true,
                children: exercise.fields
                    .map((field) => Card(
                          child: ListTile(
                            selected: true,
                            onTap: () {
                              setState(() {
                                exercise.fields.remove(field);
                              });
                              additionalState(() {});
                            },
                            title: Text(
                              "${field.name}: ${field.value} (${field.type.name})",
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                        ))
                    .toList(),
              ));
              widgets.add(const SizedBox(height: 8));
            }

            // Frequency-sorted field name list from all sources
            List<Activity> activities = _allSourceActivities();
            Map<String, int> fieldNameFrequency = {};

            for (var activity in activities) {
              for (var workout in activity.workouts) {
                for (var ex in workout.exercises) {
                  Set<String> seenInExercise = {};
                  for (var field in ex.fields) {
                    if (seenInExercise.add(field.name)) {
                      fieldNameFrequency[field.name] =
                          (fieldNameFrequency[field.name] ?? 0) + 1;
                    }
                  }
                }
              }
            }

            // Exclude names already in current exercise
            Set<String> currentFieldNames =
                exercise.fields.map((f) => f.name).toSet();

            // Sort by frequency descending, filter by search
            List<MapEntry<String, int>> sortedNames = fieldNameFrequency.entries
                .where((e) => !currentFieldNames.contains(e.key))
                .where((e) => removeDiacritics(e.key).toLowerCase().contains(
                    removeDiacritics(searchController.text).toLowerCase()))
                .toList()
              ..sort((a, b) => b.value.compareTo(a.value));

            widgets.add(ExpansionTile(
              title: const Text("Add fields"),
              initiallyExpanded: true,
              dense: true,
              children: sortedNames
                  .map((entry) => Card(
                        child: ListTile(
                          title: Text(entry.key),
                          onTap: () async {
                            String fieldName = entry.key;

                            // Collect all types observed for this field name
                            Set<FieldType> observedTypes = {};
                            for (var a in activities) {
                              for (var w in a.workouts) {
                                for (var ex in w.exercises) {
                                  for (var f in ex.fields) {
                                    if (f.name == fieldName) {
                                      observedTypes.add(f.type);
                                    }
                                  }
                                }
                              }
                            }

                            // Step A — type selection
                            FieldType? selectedType;
                            if (observedTypes.length == 1) {
                              selectedType = observedTypes.first;
                            } else {
                              selectedType = await _showTypeSelectionDialog(
                                  context, observedTypes.toList());
                            }
                            if (selectedType == null) return;

                            // Collect value frequencies for this name + type
                            Map<String, int> valueFrequency = {};
                            for (var a in activities) {
                              for (var w in a.workouts) {
                                for (var ex in w.exercises) {
                                  for (var f in ex.fields) {
                                    if (f.name == fieldName &&
                                        f.type == selectedType) {
                                      if (f.value.isNotEmpty) {
                                        valueFrequency[f.value] =
                                            (valueFrequency[f.value] ?? 0) + 1;
                                      }
                                    }
                                  }
                                }
                              }
                            }

                            List<MapEntry<String, int>> frequentValues =
                                valueFrequency.entries.toList();

                            // Step B — value selection
                            if (!context.mounted) return;
                            String? selectedValue =
                                await _showValueSelectionDialog(context,
                                    fieldName, selectedType, frequentValues);
                            if (selectedValue == null) return;

                            // Step C — add field
                            Field newField =
                                Field(fieldName, selectedType, selectedValue);
                            if (exercise.fields
                                .any((f) => f.name == newField.name)) {
                              if (mounted) {
                                await alertDialogOK(this.context, "Duplicate",
                                    "A field named '${newField.name}' already exists in ${exercise.name}.");
                              }
                            } else {
                              setState(() {
                                exercise.fields.add(newField.toUser());
                              });
                              additionalState(() {});
                            }
                          },
                        ),
                      ))
                  .toList(),
            ));

            return listDialog(
              "${exercise.name} fields",
              searchController,
              setFocus,
              searchController.text.isNotEmpty
                  ? 'Add field: ${searchController.text}'
                  : 'Add field',
              () async {
                final field = await dialogs.fieldDialog(
                  context,
                  Field("", FieldType.Number, ""),
                  "Add field",
                );
                if (field != null) {
                  if (exercise.fields.any((f) => f.name == field.name)) {
                    if (mounted) {
                      await alertDialogOK(this.context, "Duplicate",
                          "A field named '${field.name}' already exists in ${exercise.name}.");
                    }
                  } else {
                    setState(() {
                      exercise.fields.add(field.toUser());
                    });
                    additionalState(() {});
                  }
                }
              },
              standardList(widgets),
              context,
              additionalState,
              showSourceFilter: false,
            );
          },
        );
      },
    );
    searchController.clear();
    searchControllerFocus = false;
  }

  // --- Exercise list management ---

  void removeExercise(int index) {
    alertDialogOKCancel(context, "Delete ${exercises[index].name}",
        "Do you want to delete the exercise ${exercises[index].name}?", () {
      setState(() {
        exercises.removeAt(index);
      });
    });
  }

  void removeField(Exercise exercise, int fieldIndex) {
    alertDialogOKCancel(context, "Delete ${exercise.fields[fieldIndex].name}",
        "Do you want to delete the field ${exercise.fields[fieldIndex].name}?",
        () {
      setState(() {
        exercise.fields.removeAt(fieldIndex);
      });
    });
  }

  void reorderExercises(int oldIndex, int newIndex) {
    setState(() {
      if (oldIndex < newIndex) {
        newIndex -= 1;
      }
      final exercise = exercises.removeAt(oldIndex);
      exercises.insert(newIndex, exercise);
    });
  }

  // --- Create workout ---

  void onCreate() {
    if (!formKey.currentState!.validate()) return;

    final workoutName = workoutNameController.text.trim();
    if (workoutName.isEmpty) return;

    if (widget.session.focusActivity
        .workoutIsNameDuplicate(Workout(workoutName))) {
      alertDialogOK(context, "Duplicate",
          "A workout named '$workoutName' already exists.");
      return;
    }

    final newWorkout = Workout(workoutName);

    for (final pending in exercises) {
      final exercise = Exercise(pending.name);
      for (final field in pending.fields) {
        exercise.addField(field);
      }
      newWorkout.addExercise(exercise);
    }

    widget.session.focusActivity.addWorkout(newWorkout);
    widget.session.focusActivity.getWorkout(newWorkout.name, false).isSelected =
        true;
    widget.session.focusWorkout =
        widget.session.focusActivity.getWorkout(newWorkout.name, false);

    if (saveAsPreset) {
      context.read<ActivityPresets>().saveDefaultUserWorkout(
            widget.session.focusActivity,
            widget.session.focusWorkout,
          );
    }

    Navigator.of(context).pop(newWorkout);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        padding:
            const EdgeInsets.only(top: 20, bottom: 20, left: 20, right: 20),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.8,
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  "Create Workout",
                  style: TextStyle(fontSize: 30),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: workoutNameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: "enter workout name",
                    labelText: "Workout name",
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a workout name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ReorderableListView(
                    onReorder: reorderExercises,
                    footer: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: TextButton(
                        onPressed: addExercise,
                        child: const Text("Add exercise"),
                      ),
                    ),
                    children: <Widget>[
                      for (int i = 0; i < exercises.length; i++)
                        ReorderableDragStartListener(
                          key: Key(i.toString()),
                          index: i,
                          child: Card(
                            child: ExpansionTile(
                              initiallyExpanded: true,
                              shape: const Border(),
                              title: GestureDetector(
                                onLongPress: () => removeExercise(i),
                                child: Text(exercises[i].name),
                              ),
                              children: [
                                for (int j = 0;
                                    j < exercises[i].fields.length;
                                    j++)
                                  ListTile(
                                    dense: true,
                                    onLongPress: () =>
                                        removeField(exercises[i], j),
                                    title: Text(
                                        "${exercises[i].fields[j].name}: ${exercises[i].fields[j].value} (${exercises[i].fields[j].type.name})"),
                                  ),
                                TextButton(
                                  onPressed: () => addField(exercises[i]),
                                  child: const Text("Add field"),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Switch(
                      value: saveAsPreset,
                      onChanged: (bool value) {
                        setState(() {
                          saveAsPreset = value;
                        });
                      },
                    ),
                    const Text("Save as preset"),
                  ],
                ),
                Container(
                  alignment: FractionalOffset.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text("Cancel"),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: onCreate,
                        child: const Text("Create"),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
