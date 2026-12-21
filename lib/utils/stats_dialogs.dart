import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/widgets/year_selector.dart';
import 'package:provider/provider.dart';

class CalendarDialog extends StatelessWidget {
  final String title;
  final DateTime month;
  final void Function(DateTime date)? onDatePressed;

  const CalendarDialog({
    super.key,
    required this.title,
    required this.month,
    this.onDatePressed,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required DateTime date,
    void Function(DateTime date)? onDatePressed,
  }) {
    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return CalendarDialog(
          title: title,
          month: date,
          onDatePressed: onDatePressed,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 30),
            ),
            const SizedBox(height: 16),
            Column(
              children: [
                // Weekday headers
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Text('Mon', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Tue', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Wed', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Thu', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Fri', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Sat', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Sun', style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 8),
                // Calendar grid
                _CalendarGrid(
                  month: month,
                  onDatePressed: onDatePressed,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text("Close"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  final DateTime month;
  final void Function(DateTime date)? onDatePressed;

  const _CalendarGrid({
    required this.month,
    this.onDatePressed,
  });

  @override
  Widget build(BuildContext context) {
    // Get first day of month and number of days
    final firstDayOfMonth = DateTime(month.year, month.month, 1);
    final lastDayOfMonth = DateTime(month.year, month.month + 1, 0);
    final daysInMonth = lastDayOfMonth.day;

    // Get the weekday of the first day (1 = Monday, 7 = Sunday)
    final firstWeekday = firstDayOfMonth.weekday;

    // Calculate total cells needed (leading empty cells + days)
    final leadingEmptyCells = firstWeekday - 1; // Adjust for Monday start
    final totalCells = leadingEmptyCells + daysInMonth;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: 1,
      ),
      itemCount: totalCells,
      itemBuilder: (context, index) {
        // Empty cells before first day
        if (index < leadingEmptyCells) {
          return const SizedBox.shrink();
        }

        final day = index - leadingEmptyCells + 1;
        final currentDate = DateTime(month.year, month.month, day);

        final hasActivity =
            context.read<Sessions>().dateHasActivity(currentDate);

        return FilledButton(
          onPressed: hasActivity
              ? () {
                  onDatePressed?.call(currentDate);
                  log('Session pressed for $currentDate');
                }
              : null,
          style: FilledButton.styleFrom(
            padding: EdgeInsets.zero,
          ),
          child: Text(
            day.toString(),
            style: const TextStyle(fontSize: 14),
          ),
        );
      },
    );
  }
}

/// Year selector above a chart, both following the stats year selection.
/// The chart is rebuilt from scratch when the year changes since the charts
/// compute their data once in initState.
class YearStatsChart extends StatelessWidget {
  final Widget Function(int year) builder;

  const YearStatsChart(this.builder, {super.key});

  @override
  Widget build(BuildContext context) {
    final year = context.watch<AppData>().statsYear;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const YearSelector(),
          KeyedSubtree(key: ValueKey(year), child: builder(year)),
        ],
      ),
    );
  }
}

Future<void> statsDialog(String title, Widget chart, BuildContext context) {
  return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          contentPadding: const EdgeInsets.only(right: 8, left: 8),
          insetPadding: const EdgeInsets.only(right: 8, left: 8),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 30),
              ),
              const SizedBox(
                height: 16,
              )
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: chart,
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Close'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      });
}
