import 'dart:developer';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:logger/logger.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/screens/stats/stats_exercises_screen.dart';
import 'package:nextcolor/utils/stats_dialogs.dart';
import 'package:nextcolor/widgets/general_bar_chart.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:nextcolor/widgets/year_selector.dart';
import 'package:provider/provider.dart';

class StatsGeneralScreen extends StatefulWidget {
  const StatsGeneralScreen({super.key});

  @override
  State<StatsGeneralScreen> createState() => _StatsGeneralScreenState();
}

class _StatsGeneralScreenState extends State<StatsGeneralScreen> {
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Center(
                      child: Text(
                    "General Charts",
                    textScaler: TextScaler.linear(2),
                  )),
                ),
              ),
            ),
            const YearSelector(),
            GeneralCharts(context, context.watch<AppData>().statsYear),
          ]),
        ],
      ),
    );
  }
}

class GeneralCharts extends StatelessWidget {
  final int year;
  late final Map activitiesTotal;
  late final Map locationsTotal;
  late final Map activeDays;
  late final Map workoutsTotal;
  late final Map durationTotal;
  late final Map exertionTotal;
  late final Map exertionAverage;
  late final Map exercisesTotal;

  final logger = Logger();

  GeneralCharts(BuildContext context, this.year, {super.key}) {
    activitiesTotal = context.read<Sessions>().activitiesTotalsPerYear(year);
    workoutsTotal = context.read<Sessions>().workoutsTotalsPerYear(year);
    exercisesTotal = context.read<Sessions>().exerciseTotalsPerYear(year);
    locationsTotal = context.read<Sessions>().locationsTotalsPerYear(year);
    activeDays = year == 0
        ? context.read<Sessions>().activeDaysPerYear()
        : context.read<Sessions>().activeDaysPerMonth(year);
    durationTotal = year == 0
        ? context.read<Sessions>().durationPerYear()
        : context.read<Sessions>().durationPerMonth(year);
    exertionTotal = context.read<Sessions>().exertionPerMonth(year);
    exertionAverage = year == 0
        ? context.read<Sessions>().exertionAveragePerYear()
        : context.read<Sessions>().exertionAveragePerMonth(year);
  }

  /// Headline average across the non-zero bars of a chart data map.
  double _averageOfNonZero(Map data) {
    final values =
        data.values.where((v) => (v as num) > 0).cast<num>().toList();
    if (values.isEmpty) return 0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  /// Info button explaining the Borg CR10 scale used for the exertion average.
  Widget _exertionInfoButton() {
    return InfoButton(
      title: "Exertion (Borg CR10)",
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
              "Exertion is rated per session on the Borg CR10 scale. The average uses the following values:"),
          const SizedBox(height: 8),
          for (int i = 0; i < borgCR10.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text("${i + 1}  —  ${borgCR10[i]}"),
            ),
        ],
      ),
    );
  }

  List<Widget> statsDisplay(BuildContext context) {
    var statsWidgets = <Widget>[];

    // check all bouldering
    // sort by locations
    // sort by different colors / grading system change
    // line per color in one line graph
    // flashes with ant line?
    // bar chart with per month average?

    // sessions

    if (!activeDays.values.every((value) => value == 0)) {
      if (year == 0) {
        final List<int> yearKeys = activeDays.keys.cast<int>().toList()..sort();
        void onYearTapped(int idx) {
          final tappedYear = yearKeys[idx];
          final monthData =
              context.read<Sessions>().activeDaysPerMonth(tappedYear);
          statsDialog(
              tappedYear.toString(),
              GeneralBarChart(
                "${monthData.values.reduce((s, e) => s + e)} active ${monthData.values.reduce((s, e) => s + e) == 1 ? "day" : "days"}",
                400,
                monthData,
                graphColors[0],
                SideTitles(
                  showTitles: true,
                  reservedSize: 100,
                  getTitlesWidget: (value, meta) => RotatedBox(
                    quarterTurns: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: Text(
                          " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                          overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ),
                (event, response) {},
              ),
              context);
        }

        // Ensure every year with any session appears (fill 0 for years with no data)
        for (final y in context.read<Sessions>().allSessionYears()) {
          activeDays.putIfAbsent(y, () => 0);
        }
        final sortedActiveDays = Map.fromEntries((activeDays.entries.toList()
              ..sort((a, b) => (a.key as int).compareTo(b.key as int)))
            .map((e) => MapEntry(e.key, e.value)));

        statsWidgets.add(GeneralBarChart(
          "${sortedActiveDays.values.reduce((sum, element) => sum + element)} active ${sortedActiveDays.values.reduce((sum, element) => sum + element) == 1 ? "day" : "days"}",
          450,
          sortedActiveDays,
          graphColors[0],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onYearTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(" ${yearKeys[value.toInt()]}",
                      overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onYearTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
        ));
      } else {
        void onMonthTapped(int monthIndex) {
          CalendarDialog.show(
            context,
            title: DateFormat('MMMM').format(DateTime(0, monthIndex + 1)),
            date: DateTime(context.read<AppData>().statsYear, monthIndex + 1),
            onDatePressed: (date) {
              log('Selected date: $date');
            },
          );
        }

        statsWidgets.add(GeneralBarChart(
          "${activeDays.values.reduce((sum, element) => sum + element)} active ${activeDays.values.reduce((sum, element) => sum + element) == 1 ? "day" : "days"}",
          450,
          activeDays,
          graphColors[0],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onMonthTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(
                      " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                      overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onMonthTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
        ));
      }
    }

    if (!durationTotal.values.every((value) => value == 0)) {
      if (year == 0) {
        final List<int> yearKeys = durationTotal.keys.cast<int>().toList()
          ..sort();
        void onYearTapped(int idx) {
          final tappedYear = yearKeys[idx];
          final monthData =
              context.read<Sessions>().durationPerMonth(tappedYear);
          if (!monthData.values.every((v) => v == 0)) {
            statsDialog(
                tappedYear.toString(),
                GeneralBarChart(
                  "${monthData.values.reduce((s, e) => s + e).toInt()} active hours",
                  400,
                  monthData,
                  graphColors[1],
                  SideTitles(
                    showTitles: true,
                    reservedSize: 100,
                    getTitlesWidget: (value, meta) => RotatedBox(
                      quarterTurns: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: Text(
                            " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                  (event, response) {},
                ),
                context);
          }
        }

        // Ensure every year with any session appears (fill 0 for years with no duration)
        for (final y in context.read<Sessions>().allSessionYears()) {
          durationTotal.putIfAbsent(y, () => 0);
        }
        final sortedDuration = Map.fromEntries((durationTotal.entries.toList()
              ..sort((a, b) => (a.key as int).compareTo(b.key as int)))
            .map((e) => MapEntry(e.key, e.value)));

        statsWidgets.add(GeneralBarChart(
          "${sortedDuration.values.reduce((sum, element) => sum + element).toInt()} active hours",
          450,
          sortedDuration,
          graphColors[1],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onYearTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(" ${yearKeys[value.toInt()]}",
                      overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onYearTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
        ));
      } else {
        void onMonthTapped(int monthIndex) {
          Map<String, int> durationPerDay = context
              .read<Sessions>()
              .durationPerDay(
                  DateTime(context.read<AppData>().statsYear, monthIndex + 1));
          log(durationPerDay.toString());
          log(durationPerDay.values.runtimeType.toString());
          log(durationPerDay.values
              .reduce((sum, element) => sum + element)
              .toInt()
              .toString());
          if (durationPerDay.isNotEmpty) {
            statsDialog(
                DateFormat('MMMM').format(DateTime(0, monthIndex + 1)),
                GeneralBarChart(
                  "${durationPerDay.values.reduce((sum, element) => sum + element).toInt()} active hours",
                  300,
                  durationPerDay,
                  graphColors[1],
                  SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    getTitlesWidget: (value, meta) => Text(
                        value.toInt().toString(),
                        overflow: TextOverflow.ellipsis),
                  ),
                  (event, response) {},
                ),
                context);
          }
        }

        statsWidgets.add(GeneralBarChart(
          "${durationTotal.values.reduce((sum, element) => sum + element).toInt()} active hours",
          450,
          durationTotal,
          graphColors[1],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onMonthTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(
                      " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                      overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onMonthTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
        ));
      }
    }

    // exertion (average)
    if (!exertionAverage.values.every((value) => value == 0)) {
      if (year == 0) {
        final List<int> yearKeys = exertionAverage.keys.cast<int>().toList()
          ..sort();
        void onYearTapped(int idx) {
          final tappedYear = yearKeys[idx];
          final monthData =
              context.read<Sessions>().exertionAveragePerMonth(tappedYear);
          if (!monthData.values.every((v) => v == 0)) {
            statsDialog(
                tappedYear.toString(),
                GeneralBarChart(
                  "${_averageOfNonZero(monthData).toStringAsFixed(1)} average exertion",
                  400,
                  monthData,
                  graphColors[2],
                  SideTitles(
                    showTitles: true,
                    reservedSize: 100,
                    getTitlesWidget: (value, meta) => RotatedBox(
                      quarterTurns: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: Text(
                            " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                  (event, response) {},
                  info: _exertionInfoButton(),
                  tooltipFractionDigits: 1,
                ),
                context);
          }
        }

        // Ensure every year with any session appears (fill 0 for years with no exertion)
        for (final y in context.read<Sessions>().allSessionYears()) {
          exertionAverage.putIfAbsent(y, () => 0.0);
        }
        final sortedExertion = Map.fromEntries((exertionAverage.entries.toList()
              ..sort((a, b) => (a.key as int).compareTo(b.key as int)))
            .map((e) => MapEntry(e.key, e.value)));

        statsWidgets.add(GeneralBarChart(
          "${_averageOfNonZero(sortedExertion).toStringAsFixed(1)} average exertion",
          450,
          sortedExertion,
          graphColors[2],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onYearTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(" ${yearKeys[value.toInt()]}",
                      overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onYearTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
          info: _exertionInfoButton(),
          tooltipFractionDigits: 1,
        ));
      } else {
        void onMonthTapped(int monthIndex) {
          Map<String, double> exertionPerDay = context
              .read<Sessions>()
              .exertionAveragePerDay(
                  DateTime(context.read<AppData>().statsYear, monthIndex + 1));
          if (!exertionPerDay.values.every((v) => v == 0)) {
            statsDialog(
                DateFormat('MMMM').format(DateTime(0, monthIndex + 1)),
                GeneralBarChart(
                  "${_averageOfNonZero(exertionPerDay).toStringAsFixed(1)} average exertion",
                  300,
                  exertionPerDay,
                  graphColors[2],
                  SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    getTitlesWidget: (value, meta) => Text(
                        value.toInt().toString(),
                        overflow: TextOverflow.ellipsis),
                  ),
                  (event, response) {},
                  info: _exertionInfoButton(),
                  tooltipFractionDigits: 1,
                ),
                context);
          }
        }

        statsWidgets.add(GeneralBarChart(
          "${_averageOfNonZero(exertionAverage).toStringAsFixed(1)} average exertion",
          450,
          exertionAverage,
          graphColors[2],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onMonthTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(
                      " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                      overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onMonthTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
          info: _exertionInfoButton(),
          tooltipFractionDigits: 1,
        ));
      }
    }

    // activities
    if (activitiesTotal.isNotEmpty) {
      void onBarTapped(int index) {
        final activityName = activitiesTotal.keys.toList()[index];
        if (year == 0) {
          final perYear =
              context.read<Sessions>().activityCountPerYear(activityName);
          for (final y in context.read<Sessions>().allSessionYears()) {
            perYear.putIfAbsent(y, () => 0);
          }
          final sortedPerYear = Map.fromEntries(perYear.entries.toList()
            ..sort((a, b) => (a.key as int).compareTo(b.key as int)));
          final List yearKeys = sortedPerYear.keys.toList();
          statsDialog(
              activityName,
              GeneralBarChart(
                "${sortedPerYear.values.reduce((s, e) => s + e)} sessions",
                400,
                sortedPerYear,
                graphColors[3],
                SideTitles(
                  showTitles: true,
                  reservedSize: 100,
                  getTitlesWidget: (value, meta) => RotatedBox(
                    quarterTurns: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: Text(" ${yearKeys[value.toInt()]}",
                          overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ),
                (event, response) {},
              ),
              context);
        } else {
          Map specificDays = context.read<Sessions>().activeDaysPerMonth(
              context.read<AppData>().statsYear,
              activity: activityName);

          log(activityName);
          if (specificDays.isNotEmpty) {
            statsDialog(
                activityName,
                GeneralBarChart(
                  "${specificDays.values.reduce((sum, element) => sum + element)} active ${specificDays.values.reduce((sum, element) => sum + element) == 1 ? "day" : "days"}",
                  400,
                  specificDays,
                  graphColors[3],
                  SideTitles(
                    showTitles: true,
                    reservedSize: 100,
                    getTitlesWidget: (value, meta) => RotatedBox(
                      quarterTurns: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: Text(
                            " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                  (event, response) {},
                ),
                context);
          }
        }
      }

      statsWidgets.add(
        GeneralBarChart(
          "${activitiesTotal.values.reduce((sum, element) => sum + element)} activities",
          450,
          activitiesTotal,
          graphColors[3],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onBarTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(
                    " ${activitiesTotal.keys.toList()[value.toInt()]}",
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onBarTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
          scrollToEnd: false,
        ),
      );
    }
    // workouts
    if (workoutsTotal.isNotEmpty) {
      void onBarTapped(int index) {
        final workoutName = workoutsTotal.keys.toList()[index];
        if (year == 0) {
          final perYear =
              context.read<Sessions>().workoutCountPerYear(workoutName);
          for (final y in context.read<Sessions>().allSessionYears()) {
            perYear.putIfAbsent(y, () => 0);
          }
          final sortedPerYear = Map.fromEntries(perYear.entries.toList()
            ..sort((a, b) => (a.key as int).compareTo(b.key as int)));
          final List yearKeys = sortedPerYear.keys.toList();
          statsDialog(
              workoutName,
              WorkoutDetailView(
                workoutName: workoutName,
                year: 0,
                barChart: GeneralBarChart(
                  "${sortedPerYear.values.reduce((s, e) => s + e)} sessions",
                  400,
                  sortedPerYear,
                  graphColors[4],
                  SideTitles(
                    showTitles: true,
                    reservedSize: 100,
                    getTitlesWidget: (value, meta) => RotatedBox(
                      quarterTurns: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: Text(" ${yearKeys[value.toInt()]}",
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                  (event, response) {},
                ),
              ),
              context);
        } else {
          Map specificDays = context.read<Sessions>().activeDaysPerMonth(
              context.read<AppData>().statsYear,
              workout: workoutName);
          log(workoutName);
          if (specificDays.isNotEmpty) {
            statsDialog(
                workoutName,
                WorkoutDetailView(
                  workoutName: workoutName,
                  year: year,
                  barChart: GeneralBarChart(
                    "${specificDays.values.reduce((sum, element) => sum + element)} active ${specificDays.values.reduce((sum, element) => sum + element) == 1 ? "day" : "days"}",
                    400,
                    specificDays,
                    graphColors[4],
                    SideTitles(
                      showTitles: true,
                      reservedSize: 100,
                      getTitlesWidget: (value, meta) => RotatedBox(
                        quarterTurns: 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: Text(
                              " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                              overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                    (event, response) {},
                  ),
                ),
                context);
          }
        }
      }

      statsWidgets.add(
        GeneralBarChart(
          "${workoutsTotal.values.reduce((sum, element) => sum + element)} workouts",
          450,
          workoutsTotal,
          graphColors[4],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onBarTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(
                    " ${workoutsTotal.keys.toList()[value.toInt()]}",
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onBarTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
          scrollToEnd: false,
        ),
      );
    }
    // exercises
    if (exercisesTotal.isNotEmpty) {
      void onBarTapped(int index) {
        final exerciseName = exercisesTotal.keys.toList()[index];
        statsDialog(
            "Field Chart",
            ExerciseChart(
              400,
              exerciseName,
            ),
            context);
      }

      statsWidgets.add(
        GeneralBarChart(
          "${exercisesTotal.values.reduce((sum, element) => sum + element)} exercises",
          450,
          exercisesTotal,
          graphColors[5],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onBarTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(
                    " ${exercisesTotal.keys.toList()[value.toInt()]}",
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onBarTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
          scrollToEnd: false,
        ),
      );
    }

    // locations
    if (locationsTotal.isNotEmpty) {
      void onBarTapped(int index) {
        final locationKey = locationsTotal.keys.toList()[index];
        final locationName =
            context.read<Sessions>().locationNameOfKey(locationKey);
        if (year == 0) {
          final perYear =
              context.read<Sessions>().locationCountPerYear(locationKey);
          for (final y in context.read<Sessions>().allSessionYears()) {
            perYear.putIfAbsent(y, () => 0);
          }
          final sortedPerYear = Map.fromEntries(perYear.entries.toList()
            ..sort((a, b) => (a.key as int).compareTo(b.key as int)));
          final List yearKeys = sortedPerYear.keys.toList();
          statsDialog(
              locationName,
              GeneralBarChart(
                "${sortedPerYear.values.reduce((s, e) => s + e)} sessions",
                400,
                sortedPerYear,
                graphColors[6],
                SideTitles(
                  showTitles: true,
                  reservedSize: 100,
                  getTitlesWidget: (value, meta) => RotatedBox(
                    quarterTurns: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: Text(" ${yearKeys[value.toInt()]}",
                          overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ),
                (event, response) {},
              ),
              context);
        } else {
          Map specificDays = context.read<Sessions>().activeDaysPerMonth(
              context.read<AppData>().statsYear,
              location: locationKey);
          log(locationName);
          if (specificDays.isNotEmpty) {
            statsDialog(
                locationName,
                GeneralBarChart(
                  "${specificDays.values.reduce((sum, element) => sum + element)} active ${specificDays.values.reduce((sum, element) => sum + element) == 1 ? "day" : "days"}",
                  400,
                  specificDays,
                  graphColors[6],
                  SideTitles(
                    showTitles: true,
                    reservedSize: 100,
                    getTitlesWidget: (value, meta) => RotatedBox(
                      quarterTurns: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: Text(
                            " ${DateFormat('MMMM').format(DateTime(0, value.toInt() + 1))}",
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                  (event, response) {},
                ),
                context);
          }
        }
      }

      statsWidgets.add(
        GeneralBarChart(
          "${locationsTotal.keys.length} locations",
          450,
          locationsTotal,
          graphColors[6],
          SideTitles(
            showTitles: true,
            reservedSize: 100,
            getTitlesWidget: (value, meta) => RotatedBox(
              quarterTurns: 1,
              child: InkWell(
                onTap: () => onBarTapped(value.toInt()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Text(
                    " ${context.read<Sessions>().locationNameOfKey(locationsTotal.keys.toList()[value.toInt()])}",
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
          (event, response) {
            if (event is FlTapUpEvent && response?.spot != null) {
              onBarTapped(response!.spot!.touchedBarGroupIndex);
            }
          },
          showTapHint: true,
          scrollToEnd: false,
        ),
      );
    }

    if (statsWidgets.isEmpty) {
      statsWidgets.add(SizedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 48),
            Icon(
              Icons.calendar_today_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            const Center(child: Text("No session yet")),
            Center(
              child: Text(
                "Log your first session using the + tab",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ));
    }

    return statsWidgets;
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: statsDisplay(context));
  }
}

class WorkoutDetailView extends StatefulWidget {
  final String workoutName;
  final int year;
  final Widget barChart;

  const WorkoutDetailView({
    super.key,
    required this.workoutName,
    required this.year,
    required this.barChart,
  });

  @override
  State<WorkoutDetailView> createState() => _WorkoutDetailViewState();
}

class _WorkoutDetailViewState extends State<WorkoutDetailView> {
  List<String> _exerciseNames = [];
  List<ScrollController> _scrollControllers = [];
  bool _isSyncing = false;
  double _targetOffset = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_exerciseNames.isEmpty) {
      _exerciseNames = context
          .read<Sessions>()
          .exerciseNamesForWorkout(widget.workoutName, year: widget.year)
          .toList();
      _scrollControllers = List.generate(
        _exerciseNames.length,
        (_) => ScrollController(),
      );
      for (final ctrl in _scrollControllers) {
        ctrl.addListener(() => _syncScroll(ctrl));
      }
    }
  }

  void _syncScroll(ScrollController source) {
    if (_isSyncing) return;
    if (!source.hasClients) return;
    final offset = source.offset;

    // Ignore events from a chart clamped at its own max extent that would
    // pull longer charts backward — these are physics corrections, not user input.
    if (offset < _targetOffset &&
        (source.position.maxScrollExtent - offset).abs() < 1.0) {
      return;
    }

    _targetOffset = offset;
    _isSyncing = true;
    for (final ctrl in _scrollControllers) {
      if (ctrl == source || !ctrl.hasClients) continue;
      ctrl.jumpTo(offset.clamp(0.0, ctrl.position.maxScrollExtent));
    }
    _isSyncing = false;
  }

  @override
  void dispose() {
    for (final ctrl in _scrollControllers) {
      ctrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: SingleChildScrollView(
        child: Column(
          children: [
            widget.barChart,
            for (var i = 0; i < _exerciseNames.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: ExerciseChart(
                  400,
                  _exerciseNames[i],
                  year: widget.year,
                  externalScrollController: _scrollControllers[i],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
