import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_fieldobject.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/screens/stats/stats_exercises_screen.dart';
import 'package:nextcolor/utils/dialogs.dart';
import 'package:nextcolor/utils/stats_dialogs.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:nextcolor/widgets/time_form_field.dart';

class FieldsDisplay extends StatefulWidget {
  final Session session;
  final Function refresh;
  final FieldObject container;
  final Widget additionalButton;
  final bool fromActivity;

  /// Shows one row per field (icon, name, value button) instead of a
  /// horizontally scrolling strip.
  final bool tableLayout;
  final List<Field> Function(BuildContext context) suggestionFields;

  const FieldsDisplay(
    this.session,
    this.refresh,
    this.container,
    this.additionalButton, {
    required this.suggestionFields,
    this.fromActivity = false,
    this.tableLayout = false,
    super.key,
  });

  @override
  State<FieldsDisplay> createState() => _FieldDisplayController();
}

class _FieldDisplayController extends State<FieldsDisplay> {
  final Dialogs dialogs = Dialogs();
  final searchController = TextEditingController();
  bool searchControllerFocus = false;

  void setFocus(bool focus) {
    setState(() {
      searchControllerFocus = focus;
    });
  }

  @override
  Widget build(BuildContext context) => _FieldDisplayView(this);

  @override
  void dispose() {
    searchController.dispose();
    dialogs.dispose();
    super.dispose();
  }

  addField(FieldObject container, Field? field, {String name = ""}) async {
    if (field != null) {
      if (field.name == "add field") {
        field = Field(name, FieldType.values.first, "");
        field = await dialogs.fieldDialog(context, field, "Add field");
      }
      if (mounted && field != null) {
        if (container.fieldIsDuplicate(field.toUser())) {
          alertDialogOK(context, "${field.name} already in list",
              "A field with the name ${field.name} is already in the list.");
        } else {
          container.addField(field.toUser());
          searchControllerFocus = false;
          searchController.clear();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            FocusManager.instance.primaryFocus?.unfocus();
          });
          setState(() {});
          widget.refresh();
        }
      }
    }
  }

  changeField(
      FieldObject container, Field field, Function additionalState) async {
    Field? newField = await dialogs.fieldDialog(
        context, field.copyWith(), "Change ${field.name}");
    if (mounted && newField != null) {
      container.changeField(field.name, newField);
      additionalState(() {});
      setState(() {});
      widget.refresh();
    }
  }

  setField(Field field) async {
    await dialogs.changeFieldValueDialog(context, field);
    setState(() {});
    widget.refresh();
  }

  removeField(FieldObject container, Field field) async {
    container.removeField(field.name);
    widget.refresh();
    setState(() {});
  }

  changeFieldOrder(
      FieldObject container, int oldIndex, int newIndex, additionalState) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    Field field = container.fields.removeAt(oldIndex);
    container.fields.insert(newIndex, field);
    widget.refresh();
    setState(() {});
    additionalState(() {});
  }
}

class _FieldDisplayView extends StatelessWidget {
  final _FieldDisplayController state;

  const _FieldDisplayView(this.state);

  Future<Field?> editFieldDialog(FieldObject container, BuildContext context) {
    state.searchController.clear();
    state.searchControllerFocus = false;
    return showDialog<Field>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, additionalState) {
            // Existing fields — reorderable list
            List<Widget> fields = [];
            for (var field in container.fields) {
              fields.add(
                  editFieldDialogButton(container, field, additionalState));
            }

            List<Widget> widgets = [];

            widgets.add(ExpansionTile(
              title: const Text('Displayed fields (drag to reorder)'),
              initiallyExpanded: true,
              dense: true,
              children: [
                ReorderableListView(
                  scrollDirection: Axis.vertical,
                  physics: const ClampingScrollPhysics(),
                  shrinkWrap: true,
                  onReorder: (int oldIndex, int newIndex) {
                    state.changeFieldOrder(
                        container, oldIndex, newIndex, additionalState);
                  },
                  children: [
                    for (int index = 0; index < fields.length; index++)
                      ReorderableDragStartListener(
                          key: Key(index.toString()),
                          index: index,
                          child: fields[index])
                  ],
                )
              ],
            ));

            // Frequency-sorted field name list from all sources
            List<Field> sourceFields = state.widget.suggestionFields(context);
            Map<String, int> fieldNameFrequency = {};
            for (var field in sourceFields) {
              fieldNameFrequency[field.name] =
                  (fieldNameFrequency[field.name] ?? 0) + 1;
            }

            // Exclude names already in current container
            Set<String> currentFieldNames =
                container.fields.map((f) => f.name).toSet();

            // Sort by frequency descending
            List<MapEntry<String, int>> sortedNames = fieldNameFrequency.entries
                .where((e) => !currentFieldNames.contains(e.key))
                .where((e) => removeDiacritics(e.key).toLowerCase().contains(
                    removeDiacritics(state.searchController.text)
                        .toLowerCase()))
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
                            for (var f in sourceFields) {
                              if (f.name == fieldName) {
                                observedTypes.add(f.type);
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
                            for (var f in sourceFields) {
                              if (f.name == fieldName &&
                                  f.type == selectedType &&
                                  f.value.isNotEmpty) {
                                valueFrequency[f.value] =
                                    (valueFrequency[f.value] ?? 0) + 1;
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
                            await state.addField(container, newField);
                            additionalState(() {});
                          },
                        ),
                      ))
                  .toList(),
            ));

            return listDialog(
              "${container.name} fields",
              state.searchController,
              state.setFocus,
              state.searchController.text.isNotEmpty
                  ? 'Add field: ${state.searchController.text}'
                  : 'Add field',
              () {
                state.addField(
                    container, Field("add field", FieldType.values.first, ""),
                    name: state.searchController.text);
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
  }

  Widget editFieldsButton(FieldObject container) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(width: 8),
        if (state.widget.session.editMode) ...[
          InkWell(
            onTap: () async {
              await editFieldDialog(container, state.context);
            },
            borderRadius: BorderRadius.circular(12),
            child: const Icon(Icons.playlist_add_outlined),
          ),
          const SizedBox(width: 8),
        ],
        if (container.fields.isNotEmpty) ...[
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => statsDialog(
              "Field Chart",
              ExerciseChart(400, container.name,
                  year: 0, fromActivity: state.widget.fromActivity),
              state.context,
            ),
            child: const Icon(Icons.bar_chart),
          ),
          const SizedBox(width: 8),
        ],
        const InfoButton(
          title: "Fields",
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  "Fields let you track custom data, such as sets, reps, distance, or time."),
              SizedBox(height: 8),
              Text("Tap a field value to edit it."),
              SizedBox(height: 8),
              Text.rich(TextSpan(children: [
                TextSpan(text: "The "),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(Icons.playlist_add_outlined, size: 16),
                ),
                TextSpan(text: " button adds or removes fields."),
              ])),
              SizedBox(height: 8),
              Text.rich(TextSpan(children: [
                TextSpan(text: "The "),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(Icons.bar_chart, size: 16),
                ),
                TextSpan(
                    text:
                        " button shows a graph of this field's values over all your sessions."),
              ])),
            ],
          ),
        ),
      ],
    );
  }

  Widget fieldButton(FieldObject container, Field field) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4),
      child: Column(
        children: [
          Text(field.name),
          FilledButton(
              onPressed: state.widget.session.editMode
                  ? () => state.setField(field)
                  : null,
              onLongPress: state.widget.session.editMode
                  ? () => state.removeField(container, field)
                  : null,
              child: Text(field.value) // value
              ),
        ],
      ),
    );
  }

  static const _fieldIcons = {
    jsonFieldDistance: Icons.straighten,
    jsonFieldPace: Icons.speed,
    jsonFieldSpeed: Icons.speed,
    jsonFieldElevationGain: Icons.terrain,
    jsonFieldAvgHeartRate: Icons.favorite_border,
    jsonFieldMaxHeartRate: Icons.favorite,
  };

  IconData fieldIcon(Field field) =>
      _fieldIcons[field.name] ??
      switch (field.type) {
        FieldType.Number => Icons.tag,
        FieldType.Time => Icons.timer_outlined,
        FieldType.Text => Icons.notes,
      };

  Widget fieldRow(FieldObject container, Field field) {
    final editMode = state.widget.session.editMode;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(fieldIcon(field), size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(field.name)),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: editMode ? () => state.setField(field) : null,
            onLongPress:
                editMode ? () => state.removeField(container, field) : null,
            child: Text(field.value.isEmpty ? "–" : field.value),
          ),
        ],
      ),
    );
  }

  Widget buildFieldList(FieldObject container) {
    return container.fields.isEmpty
        ? Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              "(add a field using the edit button)",
              style: Theme.of(state.context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(state.context).colorScheme.onSurfaceVariant),
            ),
          )
        : state.widget.tableLayout
            ? Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  children: [
                    for (Field field in container.fields)
                      fieldRow(container, field),
                  ],
                ),
              )
            : Scrollbar(
                child: SizedBox(
                  height: 72,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    shrinkWrap: true,
                    children: <Widget>[
                      for (Field field in container.fields)
                        fieldButton(container, field),
                    ],
                  ),
                ),
              );
  }

  Widget editFieldDialogButton(
      FieldObject container, Field field, Function additionalState) {
    return Card(
      child: ListTile(
        selected: true,
        onTap: () async {
          await state.removeField(container, field);
          additionalState(() {});
        },
        title: Text(
          "${field.name}: ${field.value} (${field.type.name})",
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          softWrap: false,
        ),
      ),
    );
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

    // Sort by value (numeric) or alphabetically, then take max 5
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: state.widget.additionalButton,
            ),
            editFieldsButton(state.widget.container)
          ],
        ),
        buildFieldList(state.widget.container),
      ],
    );
  }
}
