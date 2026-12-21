import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nextcolor/models/core_field.dart';

/// Text field for a time value. Accepts seconds ("90"), minutes and seconds
/// ("1:30") or hours, minutes and seconds ("1:00:00"), and shows below the
/// field how the input is read. Store the value with [Field.normalizeTime].
class TimeFormField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool autofocus;

  const TimeFormField({
    super.key,
    required this.controller,
    this.label = "time",
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final normalized = Field.normalizeTime(value.text);
        return TextFormField(
          autofocus: autofocus,
          controller: controller,
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: label,
            hintText: "90, 1:30 or 1:00:00",
            helperText: normalized != null && normalized != value.text
                ? "= $normalized"
                : "seconds, m:ss or h:mm:ss",
            isDense: true,
          ),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9:]')),
            LengthLimitingTextInputFormatter(8),
          ],
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter a time';
            }
            if (Field.normalizeTime(value) == null) {
              return 'Invalid time (seconds, m:ss or h:mm:ss)';
            }
            return null;
          },
        );
      },
    );
  }
}
