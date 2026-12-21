
import 'package:fl_chart/fl_chart.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/models/core_activity.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:nextcolor/widgets/year_selector.dart';
import 'package:provider/provider.dart';

class StatsBoulderingColorsScreen extends StatefulWidget {
  const StatsBoulderingColorsScreen({super.key});

  @override
  State<StatsBoulderingColorsScreen> createState() =>
      _StatsBoulderingColorsScreenState();
}

class _StatsBoulderingColorsScreenState
    extends State<StatsBoulderingColorsScreen> {
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  Widget build(BuildContext context) {
    final sessions = context.read<Sessions>();
    final statsYear = context.watch<AppData>().statsYear;
    List<String> pinnedBoulderGyms = context.watch<AppData>().pinnedBoulderGyms;

    // one chart per place (see [Sessions.locationKey]), grading systems are
    // switched inside the chart
    List<String> boulderingGymKeys = [];
    Map<String, int> gymSessionCount = {};
    for (final session in sessions.sessions) {
      if ((statsYear == 0 || session.date.year == statsYear) &&
          session.activities
              .any((activity) => activity.name == jsonActivityTypeBouldering)) {
        final key = sessions.locationKey(session.location);
        gymSessionCount[key] = (gymSessionCount[key] ?? 0) + 1;
        if (session.location.type.contains(jsonLocationTypeGymGrading) &&
            !boulderingGymKeys.contains(key)) {
          boulderingGymKeys.add(key);
        }
      }
    }

    boulderingGymKeys.sort((a, b) {
      bool aIsPinned = pinnedBoulderGyms.contains(a);
      bool bIsPinned = pinnedBoulderGyms.contains(b);
      if (aIsPinned && !bIsPinned) return -1;
      if (!aIsPinned && bIsPinned) return 1;
      return (gymSessionCount[b] ?? 0).compareTo(gymSessionCount[a] ?? 0);
    });

    List<Widget> boulderingGymWidgets = [];

    for (String key in boulderingGymKeys) {
      boulderingGymWidgets.add(GymGradingSystemsChart(
        key,
        isPinned: pinnedBoulderGyms.contains(key),
        parentScrollController: _scrollController,
        key: ValueKey(key),
      ));
    }

    if (boulderingGymWidgets.isEmpty) {
      boulderingGymWidgets.add(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 48),
          Icon(
            Icons.calendar_today_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          const Center(child: Text("No gym bouldering session yet")),
          Center(
            child: Text(
              "Log your sessions using the + tab",
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ));
    }

    return SingleChildScrollView(
      controller: _scrollController,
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
                    "Color Bouldering",
                    textScaler: TextScaler.linear(2),
                  )),
                ),
              ),
            ),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                YearSelector(),
              ],
            ),
            Column(
              children: boulderingGymWidgets,
            )
          ]),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}

class ColorBoulderingChart extends StatefulWidget {
  // a [Sessions.locationKey]
  final String locationKey;
  final List<String> locationColors;
  final List<String> locationGymGradingNames;
  final int year;
  final bool isPinned;
  final ScrollController? parentScrollController;
  final bool showPin;
  final Widget? systemSelector;

  const ColorBoulderingChart(
      this.locationKey,
      this.locationColors,
      this.locationGymGradingNames,
      this.year,
      this.isPinned,
      this.parentScrollController,
      {this.showPin = true,
      this.systemSelector,
      super.key});

  @override
  State<ColorBoulderingChart> createState() => _ColorBoulderingChartState();
}

class _ColorBoulderingChartState extends State<ColorBoulderingChart> {
  List<BarChartGroupData> barChartBarData = [];
  List<BarChartGroupData> singleSessionBarChartBarData = [];
  List<BarChartGroupData> yearBarChartBarData = [];
  List<LineChartBarData> lineChartBarData = [];

  int? _tappedYear;
  int yearVisitsAmount = 0;

  List<int> gymGradingFlashes = [];
  List<int> gymGradingSents = [];
  List<int> gymGradingAttempts = [];

  List<String> locationColors = [];

  int visitsAmount = 0;

  List<int> selectedColors = [];

  late final double lineChartMinX;
  late final double lineChartMaxX;
  double lineChartWidth = 800;

  DateTime oldestEntry = DateTime.now();
  DateTime newestEntry = DateTime(0);

  double barChartHeight = 50;
  double barNamesHeight = 54;
  static const double systemSelectorHeight = 72;
  bool barHasNames = false;

  int barHeightMultiplier = 500;

  int _lastMonth = -1;

  bool _showFlashes = true;
  bool _showSents = true;
  bool _showAttempts = true;

  DateTime selectedSession = DateTime(0);

  late ScrollController _scrollBarController;

  BarChartGroupData buildBartChartGroupData(
      int x, double flash, double sent, double attempt, Color color) {
    double barWidth = 4;

    return BarChartGroupData(
      // barsSpace: barSpace,
      x: x + 1,
      showingTooltipIndicators: flash > sent && flash > attempt
          ? [0]
          : sent > attempt
              ? [1]
              : attempt > 0
                  ? [2]
                  : const [],
      // showingTooltipIndicators:
      //     flash > 0 || sent > 0 || attempt > 0 ? const [1] : const [],
      barRods: [
        BarChartRodData(
          toY: flash,
          color: color,
          width: barWidth,
          //borderRadius: BorderRadius.zero,
        ),
        BarChartRodData(
          toY: sent,
          color: multiplyColorSaturation(color, 0.66),
          width: barWidth,
          //borderRadius: BorderRadius.zero,
        ),
        BarChartRodData(
          toY: attempt,
          color: multiplyColorSaturation(color, 0.33),
          width: barWidth,
          //borderRadius: BorderRadius.zero,
        ),
      ],
    );
  }

  void setSingleBarChartDate() {
    singleSessionBarChartBarData = [];
    singleSessionBarChartBarData
        .add(buildBartChartGroupData(-1, 0, 0, 0, Colors.white));

    gymGradingFlashes = [];
    gymGradingSents = [];
    gymGradingAttempts = [];

    for (Session session in context.read<Sessions>().sessions) {
      if (context.read<Sessions>().locationKey(session.location) ==
              widget.locationKey &&
          (widget.year == 0 || session.date.year == widget.year) &&
          session.location.type.contains(jsonLocationTypeGymGrading) &&
          session.activities
              .any((activity) => activity.name == jsonActivityTypeBouldering)) {
        if (session.date.microsecondsSinceEpoch ==
            selectedSession.microsecondsSinceEpoch) {
          Activity bouldering = session.activities.firstWhere(
              (activity) => activity.name == jsonActivityTypeBouldering);

          if (const ListEquality()
              .equals(locationColors, session.location.gymGradingColors)) {
            gymGradingFlashes = bouldering.gymGradingFlashes.isNotEmpty
                ? bouldering.gymGradingFlashes
                : List.filled(locationColors.length, 0);
            gymGradingSents = bouldering.gymGradingSents.isNotEmpty
                ? bouldering.gymGradingSents
                : List.filled(locationColors.length, 0);
            gymGradingAttempts = bouldering.gymGradingAttempts.isNotEmpty
                ? bouldering.gymGradingAttempts
                : List.filled(locationColors.length, 0);

            for (int color = 0; color < locationColors.length; color++) {
              singleSessionBarChartBarData.add(buildBartChartGroupData(
                  color,
                  gymGradingAttempts[color].toDouble(),
                  gymGradingSents[color].toDouble(),
                  gymGradingFlashes[color].toDouble(),
                  stringToColor(locationColors[color])));
            }
          }
        }
      }
    }
  }

  void setYearBarChartData(int year) {
    yearBarChartBarData = [];
    yearBarChartBarData.add(buildBartChartGroupData(-1, 0, 0, 0, Colors.white));
    yearVisitsAmount = 0;

    Activity totals = Activity("");
    totals.gymGradingAttempts = List.filled(locationColors.length, 0);
    totals.gymGradingSents = List.filled(locationColors.length, 0);
    totals.gymGradingFlashes = List.filled(locationColors.length, 0);

    for (Session session in context.read<Sessions>().sessions) {
      if (context.read<Sessions>().locationKey(session.location) ==
              widget.locationKey &&
          session.date.year == year &&
          session.location.type.contains(jsonLocationTypeGymGrading) &&
          session.activities
              .any((activity) => activity.name == jsonActivityTypeBouldering)) {
        Activity bouldering = session.activities.firstWhere(
            (activity) => activity.name == jsonActivityTypeBouldering);

        if (const ListEquality()
            .equals(locationColors, session.location.gymGradingColors)) {
          yearVisitsAmount += 1;
          for (int color = 0; color < locationColors.length; color++) {
            if (bouldering.gymGradingAttempts.isNotEmpty) {
              totals.gymGradingAttempts[color] +=
                  bouldering.gymGradingAttempts[color];
            }
            if (bouldering.gymGradingSents.isNotEmpty) {
              totals.gymGradingSents[color] +=
                  bouldering.gymGradingSents[color];
            }
            if (bouldering.gymGradingFlashes.isNotEmpty) {
              totals.gymGradingFlashes[color] +=
                  bouldering.gymGradingFlashes[color];
            }
          }
        }
      }
    }

    if (yearVisitsAmount == 0) return;

    for (int color = 0; color < locationColors.length; color++) {
      yearBarChartBarData.add(buildBartChartGroupData(
          color,
          (totals.gymGradingFlashes[color] / yearVisitsAmount),
          (totals.gymGradingSents[color] / yearVisitsAmount),
          (totals.gymGradingAttempts[color] / yearVisitsAmount),
          stringToColor(locationColors[color])));
    }
  }

  void initBarChart() {
    if (widget.locationGymGradingNames.isNotEmpty) {
      barHasNames =
          widget.locationGymGradingNames.any((name) => name.trim().isNotEmpty);
    }
    if (!barHasNames) {
      barNamesHeight = 0;
    }

    Activity boulderingColorsTotals = Activity("");

    boulderingColorsTotals.gymGradingAttempts =
        List.filled(locationColors.length, 0);
    boulderingColorsTotals.gymGradingSents =
        List.filled(locationColors.length, 0);
    boulderingColorsTotals.gymGradingFlashes =
        List.filled(locationColors.length, 0);

    for (Session session in context.read<Sessions>().sessions) {
      if (context.read<Sessions>().locationKey(session.location) ==
              widget.locationKey &&
          (widget.year == 0 || session.date.year == widget.year) &&
          session.location.type.contains(jsonLocationTypeGymGrading) &&
          session.activities
              .any((activity) => activity.name == jsonActivityTypeBouldering)) {
        Activity bouldering = session.activities.firstWhere(
            (activity) => activity.name == jsonActivityTypeBouldering);

        if (const ListEquality()
            .equals(locationColors, session.location.gymGradingColors)) {
          visitsAmount += 1;
          for (int color = 0; color < locationColors.length; color++) {
            if (bouldering.gymGradingAttempts.isNotEmpty) {
              boulderingColorsTotals.gymGradingAttempts[color] +=
                  bouldering.gymGradingAttempts[color];
            }
            if (bouldering.gymGradingSents.isNotEmpty) {
              boulderingColorsTotals.gymGradingSents[color] +=
                  bouldering.gymGradingSents[color];
            }
            if (bouldering.gymGradingFlashes.isNotEmpty) {
              boulderingColorsTotals.gymGradingFlashes[color] +=
                  bouldering.gymGradingFlashes[color];
            }
          }
        }
      }
    }

    // no matching sessions: keep bars at 0 instead of 0 / 0 = NaN
    final visits = visitsAmount == 0 ? 1 : visitsAmount;

    double maxValueColor = 0;
    int maxColor = -1;

    barChartBarData = [];
    barChartBarData.add(buildBartChartGroupData(-1, 0, 0, 0, Colors.white));

    for (int color = 0; color < locationColors.length; color++) {
      if ((boulderingColorsTotals.gymGradingFlashes[color] / visits) >
          maxValueColor) {
        maxValueColor =
            (boulderingColorsTotals.gymGradingFlashes[color] / visits);
        maxColor = color;
      }
      if ((boulderingColorsTotals.gymGradingSents[color] / visits) >
          maxValueColor) {
        maxValueColor =
            (boulderingColorsTotals.gymGradingSents[color] / visits);
        maxColor = color;
      }
      if ((boulderingColorsTotals.gymGradingAttempts[color] / visits) >
          maxValueColor) {
        maxValueColor =
            (boulderingColorsTotals.gymGradingAttempts[color] / visits);
        maxColor = color;
      }

      barChartBarData.add(buildBartChartGroupData(
          color,
          (boulderingColorsTotals.gymGradingFlashes[color] / visits),
          (boulderingColorsTotals.gymGradingSents[color] / visits),
          (boulderingColorsTotals.gymGradingAttempts[color] / visits),
          stringToColor(locationColors[color])));
    }

    if (maxValueColor < 1) maxValueColor = 1;

    if (maxColor != -1) selectedColors = [maxColor];
  }

  void initLineChart() {
    lineChartBarData = [];

    if (widget.year == 0) {
      if (selectedColors.isEmpty) return;

      // All-years mode: x-axis = years, y-axis = average per visit that year.
      // One set of 3 lines (flashes/sents/attempts) per selected color.
      Map<int, int> visitsByYear = {};
      Map<int, Map<int, double>> flashesByColorYear = {};
      Map<int, Map<int, double>> sentsByColorYear = {};
      Map<int, Map<int, double>> attemptsByColorYear = {};
      for (final ci in selectedColors) {
        flashesByColorYear[ci] = {};
        sentsByColorYear[ci] = {};
        attemptsByColorYear[ci] = {};
      }

      for (final Session session in context.read<Sessions>().sessions) {
        if (context.read<Sessions>().locationKey(session.location) ==
                widget.locationKey &&
            session.location.type.contains(jsonLocationTypeGymGrading) &&
            session.activities.any(
                (activity) => activity.name == jsonActivityTypeBouldering)) {
          Activity bouldering = session.activities.firstWhere(
              (activity) => activity.name == jsonActivityTypeBouldering);

          if (const ListEquality()
              .equals(locationColors, session.location.gymGradingColors)) {
            final y = session.date.year;
            visitsByYear[y] = (visitsByYear[y] ?? 0) + 1;
            for (final ci in selectedColors) {
              if (bouldering.gymGradingFlashes.isNotEmpty) {
                flashesByColorYear[ci]![y] = (flashesByColorYear[ci]![y] ?? 0) +
                    bouldering.gymGradingFlashes[ci];
              }
              if (bouldering.gymGradingSents.isNotEmpty) {
                sentsByColorYear[ci]![y] = (sentsByColorYear[ci]![y] ?? 0) +
                    bouldering.gymGradingSents[ci];
              }
              if (bouldering.gymGradingAttempts.isNotEmpty) {
                attemptsByColorYear[ci]![y] =
                    (attemptsByColorYear[ci]![y] ?? 0) +
                        bouldering.gymGradingAttempts[ci];
              }
            }
          }
        }
      }

      final years = visitsByYear.keys.toList()..sort();

      for (final ci in selectedColors) {
        final color = stringToColor(locationColors[ci]);
        if (_showFlashes) {
          final spots = years
              .where((y) => (visitsByYear[y] ?? 0) > 0)
              .map((y) => FlSpot(y.toDouble(),
                  (flashesByColorYear[ci]![y] ?? 0) / visitsByYear[y]!))
              .toList();
          if (spots.isNotEmpty) {
            lineChartBarData.add(buildLineChartBarData(spots, color));
          }
        }
        if (_showSents) {
          final spots = years
              .where((y) => (visitsByYear[y] ?? 0) > 0)
              .map((y) => FlSpot(y.toDouble(),
                  (sentsByColorYear[ci]![y] ?? 0) / visitsByYear[y]!))
              .toList();
          if (spots.isNotEmpty) {
            lineChartBarData.add(buildLineChartBarData(
                spots, multiplyColorSaturation(color, 0.66)));
          }
        }
        if (_showAttempts) {
          final spots = years
              .where((y) => (visitsByYear[y] ?? 0) > 0)
              .map((y) => FlSpot(y.toDouble(),
                  (attemptsByColorYear[ci]![y] ?? 0) / visitsByYear[y]!))
              .toList();
          if (spots.isNotEmpty) {
            lineChartBarData.add(buildLineChartBarData(
                spots, multiplyColorSaturation(color, 0.33)));
          }
        }
        final sumSpots = years
            .where((y) => (visitsByYear[y] ?? 0) > 0)
            .map((y) => FlSpot(
                y.toDouble(),
                ((flashesByColorYear[ci]![y] ?? 0) +
                        (sentsByColorYear[ci]![y] ?? 0)) /
                    visitsByYear[y]!))
            .toList();
        if (sumSpots.isNotEmpty) {
          lineChartBarData.add(buildSumLineChartBarData(sumSpots, color));
        }
      }
      return;
    }

    List<FlSpot> attemptsSpotList = [];
    List<FlSpot> sentsSpotList = [];
    List<FlSpot> flashesSpotList = [];
    List<FlSpot> sumsSpotList = [];
    Map<int, List<FlSpot>> attemptsSpotListPerColor = {};
    Map<int, List<FlSpot>> sentsSpotListPerColor = {};
    Map<int, List<FlSpot>> flashesSpotListPerColor = {};
    // flashes + sents
    Map<int, List<FlSpot>> sumsSpotListPerColor = {};
    for (final selectedColor in selectedColors) {
      attemptsSpotListPerColor[selectedColor] = [];
      sentsSpotListPerColor[selectedColor] = [];
      flashesSpotListPerColor[selectedColor] = [];
      sumsSpotListPerColor[selectedColor] = [];
    }

    for (final Session session in context.read<Sessions>().sessions) {
      if (context.read<Sessions>().locationKey(session.location) ==
              widget.locationKey &&
          session.date.year == widget.year &&
          session.location.type.contains(jsonLocationTypeGymGrading) &&
          session.activities
              .any((activity) => activity.name == jsonActivityTypeBouldering)) {
        Activity bouldering = session.activities.firstWhere(
            (activity) => activity.name == jsonActivityTypeBouldering);

        if (const ListEquality()
            .equals(locationColors, session.location.gymGradingColors)) {
          if (session.date.isBefore(oldestEntry)) {
            oldestEntry = session.date;
          }
          if (session.date.isAfter(newestEntry)) {
            newestEntry = session.date;
          }
          int attempts = 0;
          int sents = 0;
          int flashes = 0;

          for (final selectedColor in selectedColors) {
            if (bouldering.gymGradingAttempts.isNotEmpty) {
              attempts += bouldering.gymGradingAttempts[selectedColor];
              if (attemptsSpotListPerColor.containsKey(selectedColor)) {
                if (_showAttempts) {
                  attemptsSpotListPerColor[selectedColor]!.add(FlSpot(
                      session.date.microsecondsSinceEpoch.toDouble(),
                      bouldering.gymGradingAttempts[selectedColor].toDouble()));
                }
              }
            }

            if (bouldering.gymGradingSents.isNotEmpty) {
              sents += bouldering.gymGradingSents[selectedColor];
              if (sentsSpotListPerColor.containsKey(selectedColor)) {
                if (_showSents) {
                  sentsSpotListPerColor[selectedColor]!.add(FlSpot(
                      session.date.microsecondsSinceEpoch.toDouble(),
                      bouldering.gymGradingSents[selectedColor].toDouble()));
                }
              }
            }

            if (bouldering.gymGradingFlashes.isNotEmpty) {
              flashes += bouldering.gymGradingFlashes[selectedColor];
              if (flashesSpotListPerColor.containsKey(selectedColor)) {
                if (_showFlashes) {
                  flashesSpotListPerColor[selectedColor]!.add(FlSpot(
                      session.date.microsecondsSinceEpoch.toDouble(),
                      bouldering.gymGradingFlashes[selectedColor].toDouble()));
                }
              }
            }

            int colorSum = 0;
            if (bouldering.gymGradingFlashes.isNotEmpty) {
              colorSum += bouldering.gymGradingFlashes[selectedColor];
            }
            if (bouldering.gymGradingSents.isNotEmpty) {
              colorSum += bouldering.gymGradingSents[selectedColor];
            }
            sumsSpotListPerColor[selectedColor]!.add(FlSpot(
                session.date.microsecondsSinceEpoch.toDouble(),
                colorSum.toDouble()));
          }
          sumsSpotList.add(FlSpot(
              session.date.microsecondsSinceEpoch.toDouble(),
              (flashes + sents).toDouble()));
          if (_showAttempts) {
            attemptsSpotList.add(FlSpot(
                session.date.microsecondsSinceEpoch.toDouble(),
                attempts.toDouble()));
          }
          if (_showSents) {
            sentsSpotList.add(FlSpot(
                session.date.microsecondsSinceEpoch.toDouble(),
                sents.toDouble()));
          }
          if (_showFlashes) {
            flashesSpotList.add(FlSpot(
                session.date.microsecondsSinceEpoch.toDouble(),
                flashes.toDouble()));
          }
        }
      }
    }

    Color lineColor = Colors.grey;
    if (selectedColors.length == 1) {
      lineColor = stringToColor(locationColors[selectedColors.first]);
      lineChartBarData.add(buildLineChartBarData(
          attemptsSpotList, multiplyColorSaturation(lineColor, 0.33)));
      lineChartBarData.add(buildLineChartBarData(
          sentsSpotList, multiplyColorSaturation(lineColor, 0.66)));
      lineChartBarData.add(buildLineChartBarData(flashesSpotList, lineColor));
      lineChartBarData.add(buildSumLineChartBarData(sumsSpotList, lineColor));
    } else if (selectedColors.length > 1) {
      for (final colorIndex in selectedColors) {
        Color color = stringToColor(locationColors[colorIndex]);
        lineChartBarData.add(buildLineChartBarData(
            attemptsSpotListPerColor[colorIndex]!,
            multiplyColorSaturation(color, 0.33)));
        lineChartBarData.add(buildLineChartBarData(
            sentsSpotListPerColor[colorIndex]!,
            multiplyColorSaturation(color, 0.66)));
        lineChartBarData.add(
            buildLineChartBarData(flashesSpotListPerColor[colorIndex]!, color));
        lineChartBarData.add(
            buildSumLineChartBarData(sumsSpotListPerColor[colorIndex]!, color));
      }
    }
  }

  @override
  void initState() {
    _scrollBarController = ScrollController();
    // Show the most recent entries (right end) first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollBarController.hasClients) {
        _scrollBarController
            .jumpTo(_scrollBarController.position.maxScrollExtent);
      }
    });

    locationColors = widget.locationColors;

    initBarChart();
    initLineChart();

    if (widget.year == 0) {
      // x-axis = years; derive range from session data
      final sessionYears = context
          .read<Sessions>()
          .sessions
          .where((s) =>
              context.read<Sessions>().locationKey(s.location) ==
                  widget.locationKey &&
              s.location.type.contains(jsonLocationTypeGymGrading) &&
              s.activities.any((a) => a.name == jsonActivityTypeBouldering))
          .map((s) => s.date.year)
          .toSet()
          .toList()
        ..sort();
      if (sessionYears.isEmpty) {
        // keep a non-zero range so the empty chart can still lay out
        lineChartMinX = DateTime.now().year.toDouble() - 0.5;
        lineChartMaxX = DateTime.now().year.toDouble() + 0.5;
      } else {
        lineChartMinX = sessionYears.first.toDouble() - 0.5;
        lineChartMaxX = sessionYears.last.toDouble() + 0.5;
      }
      final yearRange = sessionYears.isEmpty
          ? 1
          : (sessionYears.last - sessionYears.first + 1);
      lineChartWidth = (yearRange * 40.0).clamp(240.0, double.infinity);
    } else {
      double yearsLength =
          DateTime(widget.year + 1).microsecondsSinceEpoch.toDouble() -
              DateTime(widget.year).microsecondsSinceEpoch.toDouble();

      // no entries found: show the empty year instead of a negative width
      if (newestEntry.isBefore(oldestEntry)) {
        oldestEntry = DateTime(widget.year);
        newestEntry = DateTime(widget.year + 1);
      }

      if (newestEntry.difference(oldestEntry) < const Duration(days: 62)) {
        oldestEntry = oldestEntry.subtract(const Duration(days: 31));
        newestEntry = newestEntry.add(const Duration(days: 31));
        if (oldestEntry.microsecondsSinceEpoch.toDouble() <
            DateTime(widget.year).microsecondsSinceEpoch.toDouble()) {
          oldestEntry = DateTime(widget.year);
        }
        if (newestEntry.microsecondsSinceEpoch.toDouble() >
            DateTime(widget.year + 1).microsecondsSinceEpoch.toDouble()) {
          newestEntry = DateTime(widget.year + 1);
        }
      }

      lineChartMinX = oldestEntry.microsecondsSinceEpoch.toDouble();
      lineChartMaxX = newestEntry.microsecondsSinceEpoch.toDouble();

      lineChartWidth = 800 *
          (newestEntry.difference(oldestEntry).inMicroseconds / yearsLength);
    }

    super.initState();
  }

  BarChart buildBarChart() {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.center,
        barGroups: _tappedYear != null
            ? yearBarChartBarData
            : selectedSession == DateTime(0)
                ? barChartBarData
                : singleSessionBarChartBarData,
        barTouchData: BarTouchData(
          enabled: false,
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) => null,
          ),
        ),
        borderData: FlBorderData(
          show: false,
        ),
        gridData: const FlGridData(
          show: false,
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
                reservedSize: 98 + barNamesHeight,
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  if (value == 0) {
                    return Column(
                      children: [
                        const SizedBox(
                          height: 8,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setState(() {
                                _showFlashes = !_showFlashes;
                                initLineChart();
                              });
                            },
                            child: Icon(Icons.flash_on,
                                size: 20,
                                color: _showFlashes
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withAlpha(64)),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setState(() {
                                _showSents = !_showSents;
                                initLineChart();
                              });
                            },
                            child: Icon(Icons.flash_off,
                                size: 20,
                                color: _showSents
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withAlpha(64)),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setState(() {
                                _showAttempts = !_showAttempts;
                                initLineChart();
                              });
                            },
                            child: Icon(Icons.refresh,
                                size: 20,
                                color: _showAttempts
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withAlpha(64)),
                          ),
                        ),
                        barHasNames
                            ? const SizedBox(
                                height: 8,
                              )
                            : Container(),
                        barHasNames
                            ? const SizedBox(
                                height: 46,
                              )
                            : Container(),
                      ],
                    );
                  } else {
                    value = value - 1;
                    return Column(
                      children: [
                        const SizedBox(
                          height: 8,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: SizedBox(
                              height: 20,
                              width: selectedColors.contains(value.toInt())
                                  ? 25
                                  : 20,
                              child: FilledButton(
                                  onPressed: () {
                                    setState(() {
                                      if (selectedColors
                                          .contains(value.toInt())) {
                                        selectedColors.remove(value.toInt());
                                      } else {
                                        selectedColors.add(value.toInt());
                                      }
                                      selectedColors.sort();
                                      initLineChart();
                                    });
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: stringToColor(
                                            locationColors[value.toInt()])
                                        .withAlpha(_showFlashes ? 255 : 64),
                                  ),
                                  child: Text(
                                    () {
                                      double text = 0;
                                      if (_tappedYear != null) {
                                        final idx = value.toInt() + 1;
                                        if (idx < yearBarChartBarData.length) {
                                          text = yearBarChartBarData[idx]
                                              .barRods[0]
                                              .toY;
                                        }
                                      } else if (selectedSession ==
                                          DateTime(0)) {
                                        text =
                                            barChartBarData[value.toInt() + 1]
                                                .barRods[0]
                                                .toY;
                                      } else {
                                        text = gymGradingFlashes[value.toInt()]
                                            .toDouble();
                                      }
                                      if (text == 0) return "";
                                      return text.toStringAsFixed(
                                        selectedColors
                                                    .contains(value.toInt()) &&
                                                (selectedSession ==
                                                        DateTime(0) ||
                                                    _tappedYear != null)
                                            ? 1
                                            : 0,
                                      );
                                    }(),
                                    textScaler: const TextScaler.linear(0.7),
                                    style: TextStyle(
                                      color: locationColors[value.toInt()] ==
                                              "White"
                                          ? Colors.black
                                          : Colors.white,
                                    ),
                                  ))),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: SizedBox(
                              height: 20,
                              width: selectedColors.contains(value.toInt())
                                  ? 25
                                  : 20,
                              child: FilledButton(
                                  onPressed: () {
                                    setState(() {
                                      if (selectedColors
                                          .contains(value.toInt())) {
                                        selectedColors.remove(value.toInt());
                                      } else {
                                        selectedColors.add(value.toInt());
                                      }
                                      selectedColors.sort();
                                      initLineChart();
                                    });
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: multiplyColorSaturation(
                                            stringToColor(
                                                locationColors[value.toInt()]),
                                            0.66)
                                        .withAlpha(_showSents ? 255 : 64),
                                  ),
                                  child: Text(
                                    () {
                                      double text = 0;
                                      if (_tappedYear != null) {
                                        final idx = value.toInt() + 1;
                                        if (idx < yearBarChartBarData.length) {
                                          text = yearBarChartBarData[idx]
                                              .barRods[1]
                                              .toY;
                                        }
                                      } else if (selectedSession ==
                                          DateTime(0)) {
                                        text =
                                            barChartBarData[value.toInt() + 1]
                                                .barRods[1]
                                                .toY;
                                      } else {
                                        text = gymGradingSents[value.toInt()]
                                            .toDouble();
                                      }
                                      if (text == 0) return "";
                                      return text.toStringAsFixed(
                                        selectedColors
                                                    .contains(value.toInt()) &&
                                                (selectedSession ==
                                                        DateTime(0) ||
                                                    _tappedYear != null)
                                            ? 1
                                            : 0,
                                      );
                                    }(),
                                    textScaler: const TextScaler.linear(0.7),
                                    style: TextStyle(
                                      color: locationColors[value.toInt()] ==
                                              "White"
                                          ? Colors.black
                                          : Colors.white,
                                    ),
                                  ))),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: SizedBox(
                              height: 20,
                              width: selectedColors.contains(value.toInt())
                                  ? 25
                                  : 20,
                              child: FilledButton(
                                  onPressed: () {
                                    setState(() {
                                      if (selectedColors
                                          .contains(value.toInt())) {
                                        selectedColors.remove(value.toInt());
                                      } else {
                                        selectedColors.add(value.toInt());
                                      }
                                      selectedColors.sort();
                                      initLineChart();
                                    });
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: multiplyColorSaturation(
                                            stringToColor(
                                                locationColors[value.toInt()]),
                                            0.33)
                                        .withAlpha(_showAttempts ? 255 : 64),
                                  ),
                                  child: Text(
                                    () {
                                      double text = 0;
                                      if (_tappedYear != null) {
                                        final idx = value.toInt() + 1;
                                        if (idx < yearBarChartBarData.length) {
                                          text = yearBarChartBarData[idx]
                                              .barRods[2]
                                              .toY;
                                        }
                                      } else if (selectedSession ==
                                          DateTime(0)) {
                                        text =
                                            barChartBarData[value.toInt() + 1]
                                                .barRods[2]
                                                .toY;
                                      } else {
                                        text = gymGradingAttempts[value.toInt()]
                                            .toDouble();
                                      }
                                      if (text == 0) return "";
                                      return text.toStringAsFixed(
                                        selectedColors
                                                    .contains(value.toInt()) &&
                                                (selectedSession ==
                                                        DateTime(0) ||
                                                    _tappedYear != null)
                                            ? 1
                                            : 0,
                                      );
                                    }(),
                                    textScaler: const TextScaler.linear(0.7),
                                    style: TextStyle(
                                      color: locationColors[value.toInt()] ==
                                              "White"
                                          ? Colors.black
                                          : Colors.white,
                                    ),
                                  ))),
                        ),
                        const SizedBox(height: 6),
                        barHasNames
                            ? const SizedBox(
                                height: 8,
                              )
                            : Container(),
                        barHasNames
                            ? SizedBox(
                                height: 46,
                                child: RotatedBox(
                                  quarterTurns: 3,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      widget.locationGymGradingNames[
                                          value.toInt()],
                                      style: const TextStyle(
                                          fontSize: 10,
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  ),
                                ),
                              )
                            : Container(),
                      ],
                    );
                  }
                }),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
      ),
    );
  }

  Widget bottomTitleWidgets(double value, TitleMeta meta) {
    const style = TextStyle(
      color: Colors.grey,
      fontSize: 12,
    );
    final month = DateTime.fromMicrosecondsSinceEpoch(value.toInt()).month;
    final List<String> monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];

    if (month == _lastMonth) {
      return SideTitleWidget(meta: meta, child: Container());
    }
    _lastMonth = month;

    // Ensure we don't show a label for the very end of the year if it wraps to next year's Jan
    if (value >= lineChartMaxX) {
      return SideTitleWidget(meta: meta, child: Container());
    }

    return SideTitleWidget(
        meta: meta, child: Text(monthNames[month - 1], style: style));
  }

  LineChartBarData buildLineChartBarData(List<FlSpot> spotList, Color color) {
    return LineChartBarData(
      isCurved: true,
      curveSmoothness: 0,
      barWidth: 2,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: true),
      belowBarData: BarAreaData(show: false),
      spots: spotList,
      color: color,
    );
  }

  /// Dashed line with outlined dots for the sum of flashes and sents.
  LineChartBarData buildSumLineChartBarData(
      List<FlSpot> spotList, Color color) {
    return LineChartBarData(
      isCurved: true,
      curveSmoothness: 0,
      barWidth: 2,
      isStrokeCapRound: true,
      dashArray: [4, 4],
      dotData: FlDotData(
        show: true,
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 4,
          color: Colors.transparent,
          strokeWidth: 2,
          strokeColor: color,
        ),
      ),
      belowBarData: BarAreaData(show: false),
      spots: spotList,
      color: color,
    );
  }

  Widget buildLineChart() {
    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Scrollbar(
                  controller: _scrollBarController,
                  thickness: 6,
                  radius: const Radius.circular(10),
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scrollBarController,
                    scrollDirection: Axis.horizontal,
                    // clipBehavior: Clip.antiAliasWithSaveLayer,
                    child: Padding(
                      padding: const EdgeInsets.only(
                          top: 30.0, left: 8.0, right: 8.0, bottom: 8.0),
                      child: SizedBox(
                        width: lineChartWidth,
                        child: LineChart(LineChartData(
                          minY: 0,
                          minX: lineChartMinX,
                          maxX: lineChartMaxX,
                          lineBarsData: lineChartBarData,
                          lineTouchData: widget.year == 0
                              ? LineTouchData(
                                  handleBuiltInTouches: true,
                                  touchTooltipData: LineTouchTooltipData(
                                      getTooltipItems:
                                          (List<LineBarSpot> touchedSpots) {
                                    return touchedSpots
                                        .map((_) => null)
                                        .toList();
                                  }),
                                  touchCallback: (FlTouchEvent event,
                                      LineTouchResponse? response) {
                                    if (response?.lineBarSpots != null &&
                                        response!.lineBarSpots!.isNotEmpty) {
                                      setState(() {
                                        _tappedYear =
                                            response.lineBarSpots![0].x.round();
                                        setYearBarChartData(_tappedYear!);
                                      });
                                    }
                                    if (event is FlTapUpEvent ||
                                        event is FlLongPressEnd ||
                                        event is FlPanCancelEvent ||
                                        event is FlTapCancelEvent) {
                                      setState(() {
                                        _tappedYear = null;
                                      });
                                    }
                                  },
                                )
                              : LineTouchData(
                                  handleBuiltInTouches: true,
                                  touchTooltipData: LineTouchTooltipData(
                                      getTooltipItems:
                                          (List<LineBarSpot> touchedSpots) {
                                    return touchedSpots
                                        .map((_) => null)
                                        .toList();
                                  }),
                                  touchCallback: (FlTouchEvent event,
                                      LineTouchResponse? response) {
                                    if (response?.lineBarSpots != null) {
                                      if (response!.lineBarSpots!.isNotEmpty) {
                                        setState(() {
                                          selectedSession = DateTime
                                              .fromMicrosecondsSinceEpoch(
                                                  response.lineBarSpots![0].x
                                                      .toInt());
                                          setSingleBarChartDate();
                                        });
                                      }
                                    }
                                    if (event is FlTapUpEvent ||
                                        event is FlLongPressEnd ||
                                        event is FlPanCancelEvent ||
                                        event is FlTapCancelEvent) {
                                      setState(() {
                                        selectedSession = DateTime(0);
                                      });
                                    }
                                  },
                                ),
                          borderData: FlBorderData(
                            show: false,
                          ),
                          gridData: const FlGridData(
                            show: true,
                            drawVerticalLine: false,
                          ),
                          titlesData: FlTitlesData(
                            show: true,
                            bottomTitles: AxisTitles(
                              sideTitles: widget.year == 0
                                  ? SideTitles(
                                      showTitles: true,
                                      interval: 1,
                                      reservedSize: 30,
                                      getTitlesWidget: (value, meta) {
                                        final y = value.toInt();
                                        if (value != y.toDouble()) {
                                          return SideTitleWidget(
                                              meta: meta, child: Container());
                                        }
                                        return SideTitleWidget(
                                          meta: meta,
                                          child: Text(y.toString(),
                                              style: const TextStyle(
                                                  color: Colors.grey,
                                                  fontSize: 12)),
                                        );
                                      },
                                    )
                                  : SideTitles(
                                      showTitles: true,
                                      interval: const Duration(days: 15)
                                          .inMicroseconds
                                          .toDouble(),
                                      reservedSize: 30,
                                      getTitlesWidget: bottomTitleWidgets,
                                    ),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                  showTitles: true,
                                  interval: 1,
                                  getTitlesWidget: (value, meta) {
                                    if (value == meta.max &&
                                        value.roundToDouble() != value) {
                                      return const Text("");
                                    }
                                    return Center(
                                      child: Text(value.toInt().toString()),
                                    );
                                  }),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                        )),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: (540 +
          barNamesHeight +
          (widget.systemSelector != null ? systemSelectorHeight : 0)),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Stack(
                children: [
                  Center(
                    child: Text(
                      context
                          .read<Sessions>()
                          .locationNameOfKey(widget.locationKey),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (widget.showPin)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Tooltip(
                        message:
                            widget.isPinned ? "Unpin this gym" : "Pin to top",
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            context
                                .read<AppData>()
                                .togglePinnedBoulderGym(widget.locationKey);
                            if (widget.parentScrollController?.hasClients ??
                                false) {
                              widget.parentScrollController!.jumpTo(0);
                            }
                          },
                          child: Icon(
                            widget.isPinned
                                ? Icons.push_pin
                                : Icons.push_pin_outlined,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: InfoButton(
                      title: "Bouldering Colors",
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const InfoRow(
                              icon: Icons.flash_on,
                              text: "Flash: completed on the first try"),
                          const InfoRow(
                              icon: Icons.flash_off, text: "Sent: completed"),
                          const InfoRow(
                              icon: Icons.refresh,
                              text: "Attempt: tried but not completed"),
                          const SizedBox(height: 8),
                          const Text(
                              "Bar chart: Average per session across all visits"),
                          const SizedBox(height: 8),
                          const Text(
                              "The numbers on the color buttons show the average count per visit (flash, sent, attempt). Tap a color button to select or deselect it. Selected grades appear in the line chart below."),
                          const SizedBox(height: 8),
                          const Text(
                              "Tap the flash/sent/attempt icons below the bar chart to show or hide that type in the line chart."),
                          const SizedBox(height: 8),
                          const Text(
                              "Line chart: Progress over time for selected grades"),
                          const SizedBox(height: 8),
                          const Text(
                              "The dashed line with outlined dots shows flashes and sents combined."),
                          const SizedBox(height: 8),
                          const Text(
                              "Tap a point in the line chart to highlight that session in the bar chart. Release to return to the average view."),
                          if (widget.showPin) ...[
                            const SizedBox(height: 8),
                            const Text.rich(TextSpan(children: [
                              TextSpan(text: "Tap "),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Icon(Icons.push_pin_outlined, size: 16),
                              ),
                              TextSpan(
                                  text:
                                      " to pin this gym to the top of the list."),
                            ])),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(
                height: 8,
              ),
              if (widget.systemSelector != null)
                SizedBox(
                  height: systemSelectorHeight,
                  child: Center(child: widget.systemSelector),
                ),
              _tappedYear != null
                  ? Text(
                      "average of ${yearVisitsAmount.toString()} sessions ($_tappedYear)")
                  : selectedSession == DateTime(0)
                      ? Text("average of ${visitsAmount.toString()} sessions")
                      : Text("${selectedSession.year.toString()}-"
                          "${selectedSession.month.toString().padLeft(2, '0')}-"
                          "${selectedSession.day.toString().padLeft(2, '0')}"),
              const SizedBox(
                height: 35,
              ),
              SizedBox(
                height: (barChartHeight + 92 + barNamesHeight),
                child: buildBarChart(),
              ),
              const SizedBox(
                height: 8,
              ),
              // takes the remaining height so a wrapped title can't overflow
              Expanded(child: buildLineChart())
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _scrollBarController.dispose();
    super.dispose();
  }
}

class GymGradingSystem {
  final List<String> colors;
  // names of the most recent session, they can change without the colors
  List<String> names;
  DateTime firstUsed;
  DateTime lastUsed;
  final Set<int> years;

  GymGradingSystem(this.colors, this.names, DateTime date)
      : firstUsed = date,
        lastUsed = date,
        years = {date.year};

  bool usedIn(int year) => year == 0 || years.contains(year);
}

/// All gym grading systems used for bouldering at the place [locationKey], oldest
/// first like the year selector. Systems are told apart by their colors,
/// matching how [ColorBoulderingChart] filters sessions.
List<GymGradingSystem> gymGradingSystems(
    Sessions sessions, String locationKey) {
  final List<GymGradingSystem> systems = [];
  for (Session session in sessions.sessions) {
    if (sessions.locationKey(session.location) != locationKey ||
        !session.location.type.contains(jsonLocationTypeGymGrading) ||
        session.location.gymGradingColors.isEmpty ||
        !session.activities
            .any((activity) => activity.name == jsonActivityTypeBouldering)) {
      continue;
    }
    final colors = session.location.gymGradingColors;
    final system = systems
        .where((s) => const ListEquality().equals(s.colors, colors))
        .firstOrNull;
    if (system == null) {
      systems.add(GymGradingSystem(
          colors, session.location.gymGradingNames, session.date));
    } else {
      if (session.date.isBefore(system.firstUsed)) {
        system.firstUsed = session.date;
      }
      if (session.date.isAfter(system.lastUsed)) {
        system.lastUsed = session.date;
        system.names = session.location.gymGradingNames;
      }
      system.years.add(session.date.year);
    }
  }
  systems.sort((a, b) => a.firstUsed.compareTo(b.firstUsed));
  return systems;
}

/// One gym grade chart per gym. Offers a switcher when the gym used more
/// than one grading system in the selected stats year. Defaults to
/// [preferredColors] if given, otherwise to the newest system.
class GymGradingSystemsChart extends StatefulWidget {
  // a [Sessions.locationKey]
  final String locationKey;
  final List<String>? preferredColors;
  final List<String>? preferredNames;
  final bool isPinned;
  final ScrollController? parentScrollController;
  final bool showPin;

  const GymGradingSystemsChart(this.locationKey,
      {this.preferredColors,
      this.preferredNames,
      this.isPinned = false,
      this.parentScrollController,
      this.showPin = true,
      super.key});

  @override
  State<GymGradingSystemsChart> createState() => _GymGradingSystemsChartState();
}

class _GymGradingSystemsChartState extends State<GymGradingSystemsChart> {
  List<String>? selectedColors;
  // keeps the selector scroll position when the chart is rebuilt
  double? selectorOffset;

  bool sameColors(List<String> a, List<String>? b) =>
      const ListEquality().equals(a, b);

  String dateRange(GymGradingSystem system, bool isNewest) {
    final formatter = DateFormat('MM/yyyy');
    final first = formatter.format(system.firstUsed);
    final last = formatter.format(system.lastUsed);
    // the newest system is still in use
    if (isNewest) return "since $first";
    return first == last ? first : "$first – $last";
  }

  Widget systemSelector(List<GymGradingSystem> visible,
      GymGradingSystem selected, GymGradingSystem newest) {
    return _SystemSelector(
      initialOffset: selectorOffset,
      onScroll: (offset) => selectorOffset = offset,
      chips: [
        for (GymGradingSystem system in visible)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              selected: system == selected,
              onSelected: (_) => setState(() => selectedColors = system.colors),
              label: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (String color in system.colors)
                        Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: stringToColor(color),
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  Text(dateRange(system, system == newest),
                      style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final year = context.watch<AppData>().statsYear;
    final systems =
        gymGradingSystems(context.read<Sessions>(), widget.locationKey);

    final preferred = widget.preferredColors;
    if (preferred != null &&
        preferred.isNotEmpty &&
        !systems.any((s) => sameColors(s.colors, preferred))) {
      // the preferred system has no sessions yet
      systems.add(GymGradingSystem(
          preferred, widget.preferredNames ?? [], DateTime.now()));
    }

    if (systems.isEmpty) return Container();
    var visible = systems.where((s) => s.usedIn(year)).toList();
    if (visible.isEmpty) {
      // no sessions this year, show the preferred or newest system only
      visible = [
        systems.where((s) => sameColors(s.colors, preferred)).firstOrNull ??
            systems.last
      ];
    }

    final selected = visible
            .where((s) => sameColors(s.colors, selectedColors))
            .firstOrNull ??
        visible.where((s) => sameColors(s.colors, preferred)).firstOrNull ??
        visible.last;

    return ColorBoulderingChart(
      widget.locationKey,
      selected.colors,
      selected.names,
      year,
      widget.isPinned,
      widget.parentScrollController,
      showPin: widget.showPin,
      systemSelector: visible.length > 1
          ? systemSelector(visible, selected, systems.last)
          : null,
      key: ValueKey("$year ${selected.colors.join(",")}"),
    );
  }
}

/// Horizontally scrolling chip row with a scrollbar, like [YearSelector].
/// Starts scrolled to the right (newest) unless [initialOffset] is given,
/// so the position survives the chart being rebuilt on selection.
class _SystemSelector extends StatefulWidget {
  final List<Widget> chips;
  final double? initialOffset;
  final ValueChanged<double> onScroll;

  const _SystemSelector(
      {required this.chips, this.initialOffset, required this.onScroll});

  @override
  State<_SystemSelector> createState() => _SystemSelectorState();
}

class _SystemSelectorState extends State<_SystemSelector> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController =
        ScrollController(initialScrollOffset: widget.initialOffset ?? 0);
    _scrollController
        .addListener(() => widget.onScroll(_scrollController.offset));
    if (widget.initialOffset == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      thickness: 6,
      radius: const Radius.circular(10),
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: widget.chips),
        ),
      ),
    );
  }
}
