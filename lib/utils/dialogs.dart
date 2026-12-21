import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nextcolor/constants/constants_design.dart';

import 'package:nextcolor/models/core_field.dart';

import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/widgets/search_field.dart';
import 'package:provider/provider.dart';
import 'package:nextcolor/widgets/time_form_field.dart';

class Dialogs {
  TextEditingController fieldController = TextEditingController();
  TextEditingController fieldValueController = TextEditingController();
  FieldType fieldType = FieldType.values.first;

  Future<Field?> fieldDialog(
    BuildContext context,
    Field field,
    String title,
  ) {
    fieldController.text = field.name;
    fieldValueController.text = field.value;
    fieldType = field.type;
    final formKey = GlobalKey<FormState>();

    return showDialog<Field>(
        context: context,
        builder: (BuildContext context) {
          return StatefulBuilder(
            builder: (context, additionalState) {
              return Dialog(
                child: SizedBox(
                  height: 350,
                  width: 200,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Form(
                      key: formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                          ),
                          const SizedBox(
                            height: 20,
                          ),
                          TextFormField(
                            controller: fieldController,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              labelText: "field name",
                              isDense: true,
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a field name';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(
                            height: 10,
                          ),
                          const Text("Field type:"),
                          Row(
                            children: [
                              for (FieldType fieldT in FieldType.values)
                                Padding(
                                  padding: const EdgeInsets.all(1.0),
                                  child: FilterChip(
                                    label: Text(fieldT.name),
                                    selected: fieldType == fieldT,
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (bool selected) {
                                      additionalState(() {
                                        fieldType = fieldT;
                                        fieldValueController.clear();
                                      });
                                    },
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(
                            height: 10,
                          ),
                          fieldType == FieldType.Text
                              ? TextFormField(
                                  controller: fieldValueController,
                                  decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                    labelText: "text",
                                    isDense: true,
                                  ),
                                  validator: (value) {
                                    if (value == null) {
                                      return 'Please enter text';
                                    }
                                    return null;
                                  },
                                )
                              : const SizedBox(),
                          fieldType == FieldType.Time
                              ? TimeFormField(controller: fieldValueController)
                              : const SizedBox(),
                          fieldType == FieldType.Number
                              ? TextFormField(
                                  controller: fieldValueController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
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
                              : const SizedBox(),
                          const Spacer(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                child: const Text("Cancel"),
                                onPressed: () {
                                  clear();
                                  Navigator.of(context).pop(null);
                                },
                              ),
                              TextButton(
                                onPressed: () {
                                  if (formKey.currentState!.validate()) {
                                    if (fieldController.text.isNotEmpty) {
                                      Navigator.of(context).pop(Field(
                                              fieldController.text,
                                              fieldType,
                                              fieldType == FieldType.Time
                                                  ? Field.normalizeTime(
                                                      fieldValueController
                                                          .text)!
                                                  : fieldValueController.text)
                                          .copyWith());
                                      clear();
                                    }
                                  }
                                },
                                child: const Text("Add"),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        });
  }

  Future<void> changeFieldValueDialog(BuildContext context, Field field) {
    fieldValueController.text = field.value;
    final formKey = GlobalKey<FormState>();

    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Change ${field.name}"),
        content: Form(
          key: formKey,
          child: field.type == FieldType.Text
              ? TextFormField(
                  autofocus: true,
                  controller: fieldValueController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: "Text",
                    isDense: true,
                  ),
                  validator: (value) {
                    if (value == null) {
                      return 'Please enter some text';
                    }
                    return null;
                  },
                )
              : field.type == FieldType.Time
                  ? TimeFormField(
                      controller: fieldValueController,
                      autofocus: true,
                      label: "Time")
                  : field.type == FieldType.Number
                      ? TextFormField(
                          autofocus: true,
                          controller: fieldValueController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            labelText: "Number",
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
                              return 'Please enter a valid number';
                            }
                            return null;
                          },
                        )
                      : const SizedBox(),
        ),
        actions: [
          TextButton(
            child: const Text("Cancel"),
            onPressed: () {
              clear();
              Navigator.of(context).pop();
            },
          ),
          TextButton(
            child: const Text("Save"),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                field.value = field.type == FieldType.Time
                    ? Field.normalizeTime(fieldValueController.text)!
                    : fieldValueController.text;
                clear();
                Navigator.of(context).pop(field.value);
              }
            },
          ),
        ],
      ),
    );
  }

  clear() {
    fieldController.clear();
    fieldValueController.clear();
    fieldType = FieldType.values.first;
  }

  dispose() {
    fieldValueController.dispose();
    fieldController.dispose();
  }
}

Future<String?> textInputDialog(
    BuildContext context,
    TextEditingController controller,
    String title,
    String decoration,
    String button) {
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        title,
        textScaler: const TextScaler.linear(0.7),
      ),
      content: TextField(
        autofocus: true,
        decoration: InputDecoration(hintText: decoration),
        controller: controller,
      ),
      actions: [
        TextButton(
          child: Text(button),
          onPressed: () {
            Navigator.of(context).pop(controller.text);
            //controller.dispose();
          },
        ),
      ],
    ),
  );
}

/// Shows a submission dialog tailored to whether the item will be published
/// directly or sent for review. Returns the user's optional comment, or null
/// if cancelled.
Future<String?> publicSubmissionDialog(
    BuildContext context, String name, bool publishDirectly) {
  final controller = TextEditingController();
  final message = publishDirectly
      ? "$name will be published to the public database immediately."
      : "$name will be submitted for review before going public.";
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(message, textScaler: const TextScaler.linear(0.8)),
      content: TextField(
        decoration: const InputDecoration(hintText: "Add a comment (optional)"),
        controller: controller,
      ),
      actions: [
        TextButton(
          child: const Text("Cancel"),
          onPressed: () => Navigator.of(context).pop(),
        ),
        FilledButton(
          child: const Text("Submit"),
          onPressed: () => Navigator.of(context).pop(controller.text),
        ),
      ],
    ),
  );
}

Future<void> alertDialogOKCancel(
    BuildContext context, String title, String content, VoidCallback onPressed,
    {String ok = "OK", String cancel = "Cancel"}) {
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(
          child: Text(cancel),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            onPressed();
          },
          child: Text(ok),
        ),
      ],
    ),
  );
}

Widget standardList(List<Widget> widgets) {
  return ListView.builder(
      physics: const ClampingScrollPhysics(),
      shrinkWrap: true,
      scrollDirection: Axis.vertical,
      itemCount: widgets.length,
      itemBuilder: (context, index) {
        return (widgets[index]);
      });
}

Widget listDialog(
    String title,
    TextEditingController searchController,
    Function setFocus,
    String actionText,
    Function actionPop,
    Widget list,
    BuildContext context,
    additionalState,
    {Widget mapButton = const SizedBox(),
    bool showSourceFilter = true}) {
  return Dialog(
    insetPadding: const EdgeInsets.all(20),
    child: Container(
      padding: const EdgeInsets.only(top: 20, bottom: 20, left: 20, right: 20),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(
                left: 12,
              ),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 30,
                ),
              ),
            ),
            if (showSourceFilter) ...[
              const SizedBox(height: 8),
              SegmentedButton<String>(
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: const [
                  ButtonSegment<String>(
                      value: "all", label: Icon(Icons.all_inclusive)),
                  ButtonSegment<String>(
                      value: "public", icon: Icon(publicIcon)),
                  ButtonSegment<String>(
                      value: "user", icon: Icon(userIconSaved)),
                  ButtonSegment<String>(
                      value: "previous", icon: Icon(historyIcon)),
                ],
                selected: <String>{context.read<AppData>().userSourceSelection},
                onSelectionChanged: (selected) {
                  context
                      .read<AppData>()
                      .setUserSourceSelection(selected.first);
                  additionalState(() {});
                },
              ),
            ],
            const SizedBox(height: 8),
            Expanded(
              child: list,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Flexible(
                  child: searchField(
                      searchController, setFocus, additionalState, context),
                ),
                mapButton,
              ],
            ),
            const SizedBox(height: 8),
            Container(
              alignment: FractionalOffset.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () {
                      actionPop();
                      FocusScope.of(context).unfocus();
                      additionalState(() {
                        searchController.clear();
                        setFocus(false);
                      });
                    },
                    child: Text(actionText),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      searchController.clear();
                      Navigator.of(context).pop();
                    },
                    child: const Text("Close"),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<String?> rejectWithReasonDialog(BuildContext context, String name) {
  final reasonController = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        "Reject $name?",
        textScaler: const TextScaler.linear(0.7),
      ),
      content: TextField(
        controller: reasonController,
        autofocus: true,
        decoration: const InputDecoration(hintText: "Reason (optional)"),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text("Cancel"),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(reasonController.text),
          child: const Text("Reject"),
        ),
      ],
    ),
  );
}

Future<void> alertDialogOK(BuildContext context, String title, String content) {
  return showDialog(
      context: context,
      builder: (context) => AlertDialog(
            title: Text(title, textScaler: const TextScaler.linear(0.7)),
            content: Text(content),
            actions: [
              TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text("OK"))
            ],
          ));
}

Future<void> infoDialog(BuildContext context, String title, Widget content) {
  return showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: content,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("OK"),
        ),
      ],
    ),
  );
}
