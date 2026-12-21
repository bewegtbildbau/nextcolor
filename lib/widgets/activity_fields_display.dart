import 'package:flutter/material.dart';
import 'package:nextcolor/models/core_field.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/providers/provider_activities.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/widgets/fields_display.dart';
import 'package:provider/provider.dart';

class ActivityFieldsDisplay extends StatelessWidget {
  final Session session;
  final Function refresh;

  const ActivityFieldsDisplay(this.session, this.refresh, {super.key});

  List<Field> _activitySuggestionFields(BuildContext context) {
    final activities = [
      ...context.read<ActivityPresets>().userActivities,
      ...context.read<Sessions>().allActivities(),
      ...context.read<ActivityPresets>().publicActivities,
    ];
    final fields = <Field>[];
    for (final activity in activities) {
      fields.addAll(activity.fields);
    }
    return fields;
  }

  @override
  Widget build(BuildContext context) {
    final activity = session.focusActivity;

    if (activity.name.isEmpty ||
        (!session.editMode && activity.fields.isEmpty)) {
      return const SizedBox.shrink();
    }

    return Card(
      child: ListTile(
        title: FieldsDisplay(
          session,
          refresh,
          activity,
          Text("Fields for ${activity.name}"),
          fromActivity: true,
          tableLayout: true,
          suggestionFields: _activitySuggestionFields,
        ),
      ),
    );
  }
}
