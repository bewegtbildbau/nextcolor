import 'dart:collection';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/constants/constants_ircra.dart';
import 'package:nextcolor/constants/constants_json.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:provider/provider.dart';

class SentBarChart extends StatefulWidget {
  final String name;
  final String text;
  final bool showLineGraph;
  final List<TotalSent> totalSents;
  final bool showGradeSystemSelector;
  final String initalGradeSystem;

  const SentBarChart(this.name, this.text, this.showLineGraph, this.totalSents,
      {super.key,
      this.showGradeSystemSelector = false,
      this.initalGradeSystem = "French"});

  @override
  State<SentBarChart> createState() => _SentBarChartState();
}

class _SentBarChartState extends State<SentBarChart> {
  Set<String> selectedActivities = {};
  Set<String> selectedStyles = {};

  List<LineChartBarData> lineChartBarData = [];
  DateTime selectedSession = DateTime(0);
  int _selectedYear = 0;

  String _displayGradeSystem = "French";

  String _autoDetectGradeSystem() {
    if (widget.totalSents.isEmpty) return _displayGradeSystem;
    final Map<String, int> counts = {};
    for (final sent in widget.totalSents) {
      final total = sent.styleAmount.values.fold(0, (a, b) => a + b);
      counts[sent.gradeSystem] = (counts[sent.gradeSystem] ?? 0) + total;
    }
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  /// Returns a numeric value for a grade suitable for use as a line chart y-value.
  /// For IRCRA, parses the grade as int. For all others, uses the index in the
  /// combined bouldering+climbing grade list. Returns -1 if unmappable.
  int _gradeToInt(String grade, String gradeSystem) {
    if (gradeSystem == ircraGradeSystem) return int.tryParse(grade) ?? -1;
    final gradeList = getBoulderingGradingSystemList(gradeSystem)
        .followedBy(getClimbingGradingSystemList(gradeSystem))
        .toList();
    return gradeList.indexOf(grade);
  }

  List<TotalSent> get _displaySents {
    final target = _displayGradeSystem;
    if (!widget.showGradeSystemSelector) {
      return widget.totalSents;
    }

    final List<TotalSent> result = [];
    for (final sent in widget.totalSents) {
      String displayGrade;
      if (sent.gradeSystem == target) {
        displayGrade = sent.grade;
      } else {
        final ircra = convertToIRCRA(sent.grade, sent.gradeSystem);
        if (ircra == null) continue;
        final converted = convertFromIRCRA(ircra, target);
        if (converted == null) continue;
        displayGrade = converted;
      }

      TotalSent? existing;
      for (final s in result) {
        if (s.grade == displayGrade &&
            s.activity == sent.activity &&
            s.date == sent.date) {
          existing = s;
          break;
        }
      }
      if (existing == null) {
        result.add(TotalSent(displayGrade, target,
            activity: sent.activity, date: sent.date));
        existing = result.last;
      }
      sent.styleAmount.forEach((style, amount) {
        existing!.styleAmount
            .update(style, (v) => v + amount, ifAbsent: () => amount);
      });
    }

    final gradeList = getBoulderingGradingSystemList(target)
        .followedBy(getClimbingGradingSystemList(target))
        .toList();
    result.sort((a, b) {
      final aIdx = gradeList.indexOf(a.grade);
      final bIdx = gradeList.indexOf(b.grade);
      if (aIdx != -1 && bIdx != -1) return aIdx.compareTo(bIdx);
      final aNum = int.tryParse(a.grade);
      final bNum = int.tryParse(b.grade);
      if (aNum != null && bNum != null) return aNum.compareTo(bNum);
      return a.grade.compareTo(b.grade);
    });
    return result;
  }

  Set<String> get distinctActivities {
    return widget.totalSents.map((ts) => ts.activity).toSet();
  }

  List<TotalSent> get totalSentsPerMonth {
    final source =
        widget.showGradeSystemSelector ? _displaySents : widget.totalSents;
    final List<TotalSent> result = [];
    for (final totalSent in source) {
      final newDate = DateTime(totalSent.date.year, totalSent.date.month);
      final existing = result.cast<TotalSent?>().firstWhere(
          (ts) =>
              ts!.date == newDate &&
              ts.activity == totalSent.activity &&
              ts.grade == totalSent.grade &&
              ts.gradeSystem == totalSent.gradeSystem,
          orElse: () => null);
      if (existing == null) {
        result.add(totalSent.copyWith(date: newDate));
      } else {
        totalSent.styleAmount.forEach((style, amount) {
          existing.styleAmount
              .update(style, (v) => v + amount, ifAbsent: () => amount);
        });
      }
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    if (widget.showGradeSystemSelector) {
      _displayGradeSystem = _autoDetectGradeSystem();
    } else {
      _displayGradeSystem = widget.initalGradeSystem;
    }
    _initializeSelectedActivities();
    _initializeSelectedStyles();
  }

  void _initializeSelectedActivities() {
    selectedActivities = distinctActivities;
    selectedSession = DateTime(0);
  }

  void _initializeSelectedStyles() {
    selectedStyles =
        widget.totalSents.expand((ts) => ts.styleAmount.keys).toSet();
  }

  void toggleActivity(String activity) {
    setState(() {
      if (selectedActivities.contains(activity)) {
        selectedActivities.remove(activity);
      } else {
        selectedActivities.add(activity);
      }
    });
  }

  void toggleStyle(String style) {
    setState(() {
      if (selectedStyles.contains(style)) {
        selectedStyles.remove(style);
      } else {
        selectedStyles.add(style);
      }
    });
  }

  void _showGradeSystemDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text("Display grades as"),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            child: Text("Bouldering",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          ...boulderingGradingSystems.map((s) => SimpleDialogOption(
                onPressed: () {
                  setState(() => _displayGradeSystem = s);
                  Navigator.of(dialogContext).pop();
                },
                child: Text(s,
                    style: TextStyle(
                        color: s == _displayGradeSystem
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onSurface)),
              )),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            child: Text("Climbing",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          ...climbingGradingSystems.map((s) => SimpleDialogOption(
                onPressed: () {
                  setState(() => _displayGradeSystem = s);
                  Navigator.of(dialogContext).pop();
                },
                child: Text(s,
                    style: TextStyle(
                        color: s == _displayGradeSystem
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onSurface)),
              )),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            child: Text("Combined",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          ...[ircraGradeSystem].map((s) => SimpleDialogOption(
                onPressed: () {
                  setState(() => _displayGradeSystem = s);
                  Navigator.of(dialogContext).pop();
                },
                child: Text(s,
                    style: TextStyle(
                        color: s == _displayGradeSystem
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onSurface)),
              )),
        ],
      ),
    );
  }

  List<BarChartGroupData> sentGraphChartData(List<TotalSent> totalSents) {
    var barChartData = <BarChartGroupData>[];

    for (int idx = 0; idx < totalSents.length; idx++) {
      final totalSent = totalSents.elementAt(idx);
      var newMap = SplayTreeMap<String, int>.from(
          totalSent.styleAmount, (a, b) => b.compareTo(a));

      List<BarChartRodData> barRods = [];

      newMap.forEach((key, value) {
        if (selectedStyles.contains(key)) {
          Color color = styleToColor(key);

          barRods.add(
            BarChartRodData(
              toY: value.toDouble(),
              color: color,
              width: 5,
              borderRadius: BorderRadius.zero,
            ),
          );
        }
      });

      int highestRodIndex = 0;
      double highestY = 0.0;

      for (int i = 0; i < barRods.length; i++) {
        if (barRods[i].toY > highestY) {
          highestY = barRods[i].toY;
          highestRodIndex = i;
        }
      }

      if (barRods.isNotEmpty) {
        barChartData.add(
          BarChartGroupData(
            x: idx,
            barRods: barRods,
            showingTooltipIndicators: [highestRodIndex],
            barsSpace: 2,
          ),
        );
      }
    }
    return barChartData;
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

  bool get _isAllYears => context.read<AppData>().statsYear == 0;

  String get _displayText {
    if (!widget.showLineGraph) return widget.text;
    final Iterable<TotalSent> filtered;
    if (_isAllYears && _selectedYear != 0) {
      filtered = widget.totalSents.where((ts) => ts.date.year == _selectedYear);
    } else if (!_isAllYears && selectedSession != DateTime(0)) {
      filtered = widget.totalSents.where((ts) =>
          ts.date.year == selectedSession.year &&
          ts.date.month == selectedSession.month);
    } else {
      filtered = widget.totalSents;
    }
    final count = filtered
        .map((ts) => DateTime(ts.date.year, ts.date.month, ts.date.day))
        .toSet()
        .length;
    return "$count ${count == 1 ? "active day" : "active days"}";
  }

  void initLineChart() {
    lineChartBarData = [];

    if (_isAllYears) {
      Map<String, Map<int, int>> highestPerStyleYear = {};

      final allYearsSents =
          widget.showGradeSystemSelector ? _displaySents : widget.totalSents;
      for (final TotalSent totalSent in allYearsSents) {
        if (!selectedActivities.contains(totalSent.activity)) continue;
        final gradeInt = _gradeToInt(totalSent.grade, totalSent.gradeSystem);
        if (gradeInt < 0) continue;
        final y = totalSent.date.year;
        totalSent.styleAmount.forEach((style, amount) {
          if (!selectedStyles.contains(style)) return;
          highestPerStyleYear.putIfAbsent(style, () => {});
          if ((highestPerStyleYear[style]![y] ?? -1) < gradeInt) {
            highestPerStyleYear[style]![y] = gradeInt;
          }
        });
      }

      highestPerStyleYear.forEach((style, yearMap) {
        final spots = yearMap.entries
            .map((e) => FlSpot(e.key.toDouble(), e.value.toDouble()))
            .toList()
          ..sort((a, b) => a.x.compareTo(b.x));
        if (spots.isNotEmpty) {
          lineChartBarData
              .add(buildLineChartBarData(spots, styleToColor(style)));
        }
      });
      return;
    }

    Map<DateTime, Map<String, int>> highestClimbing = {};
    Map<DateTime, Map<String, int>> highestBouldering = {};
    Map<DateTime, Map<String, int>> highestBoard = {};

    List<TotalSent> totalSents = totalSentsPerMonth;

    totalSents.sort((a, b) => a.date.compareTo(b.date));

    for (TotalSent totalSent in totalSents) {
      if (totalSent.date.year == context.watch<AppData>().statsYear) {
        final gradeInt = _gradeToInt(totalSent.grade, totalSent.gradeSystem);
        if (gradeInt < 0) continue;
        // climbing
        if (totalSent.activity == jsonActivityTypeClimbing &&
            selectedActivities.contains(jsonActivityTypeClimbing)) {
          totalSent.styleAmount.forEach((style, amount) {
            if (highestClimbing.containsKey(totalSent.date)) {
              if (highestClimbing[totalSent.date]!.containsKey(style)) {
                if (gradeInt > highestClimbing[totalSent.date]![style]!) {
                  highestClimbing[totalSent.date]![style] = gradeInt;
                }
              } else {
                highestClimbing[totalSent.date]![style] = gradeInt;
              }
            } else {
              highestClimbing[totalSent.date] = {style: gradeInt};
            }
          });
        }
        // bouldering
        if (totalSent.activity == jsonActivityTypeBouldering &&
            selectedActivities.contains(jsonActivityTypeBouldering)) {
          totalSent.styleAmount.forEach((style, amount) {
            if (highestBouldering.containsKey(totalSent.date)) {
              if (highestBouldering[totalSent.date]!.containsKey(style)) {
                if (gradeInt > highestBouldering[totalSent.date]![style]!) {
                  highestBouldering[totalSent.date]![style] = gradeInt;
                }
              } else {
                highestBouldering[totalSent.date]![style] = gradeInt;
              }
            } else {
              highestBouldering[totalSent.date] = {style: gradeInt};
            }
          });
        }
        // training board
        if (totalSent.activity == jsonActivityTypeTrainingBoard &&
            selectedActivities.contains(jsonActivityTypeTrainingBoard)) {
          totalSent.styleAmount.forEach((style, amount) {
            if (highestBoard.containsKey(totalSent.date)) {
              if (highestBoard[totalSent.date]!.containsKey(style)) {
                if (gradeInt > highestBoard[totalSent.date]![style]!) {
                  highestBoard[totalSent.date]![style] = gradeInt;
                }
              } else {
                highestBoard[totalSent.date]![style] = gradeInt;
              }
            } else {
              highestBoard[totalSent.date] = {style: gradeInt};
            }
          });
        }
      }
    }

    Map<String, List<FlSpot>> climbingSpotsByStyle = {};
    highestClimbing.forEach((date, styles) {
      styles.forEach((style, grade) {
        if (selectedStyles.contains(style)) {
          if (!climbingSpotsByStyle.containsKey(style)) {
            climbingSpotsByStyle[style] = [];
          }
          climbingSpotsByStyle[style]!.add(
              FlSpot(date.microsecondsSinceEpoch.toDouble(), grade.toDouble()));
        }
      });
    });

    Map<String, List<FlSpot>> boulderingSpotsByStyle = {};
    highestBouldering.forEach((date, styles) {
      styles.forEach((style, grade) {
        if (selectedStyles.contains(style)) {
          if (!boulderingSpotsByStyle.containsKey(style)) {
            boulderingSpotsByStyle[style] = [];
          }
          boulderingSpotsByStyle[style]!.add(
              FlSpot(date.microsecondsSinceEpoch.toDouble(), grade.toDouble()));
        }
      });
    });

    Map<String, List<FlSpot>> boardSpotsByStyle = {};
    highestBoard.forEach((date, styles) {
      styles.forEach((style, grade) {
        if (selectedStyles.contains(style)) {
          if (!boardSpotsByStyle.containsKey(style)) {
            boardSpotsByStyle[style] = [];
          }
          boardSpotsByStyle[style]!.add(
              FlSpot(date.microsecondsSinceEpoch.toDouble(), grade.toDouble()));
        }
      });
    });

    climbingSpotsByStyle.forEach((style, spots) {
      lineChartBarData.add(buildLineChartBarData(spots, styleToColor(style)));
    });

    boulderingSpotsByStyle.forEach((style, spots) {
      lineChartBarData.add(buildLineChartBarData(spots, styleToColor(style)));
    });

    boardSpotsByStyle.forEach((style, spots) {
      lineChartBarData.add(buildLineChartBarData(spots, styleToColor(style)));
    });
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

    if (DateTime.fromMicrosecondsSinceEpoch(value.toInt()).day != 1) {
      return SideTitleWidget(meta: meta, child: Container());
    }

    if (value >=
        DateTime(context.watch<AppData>().statsYear, 12, 31)
            .microsecondsSinceEpoch
            .toDouble()) {
      return SideTitleWidget(meta: meta, child: Container());
    }

    return SideTitleWidget(
        meta: meta, child: Text(monthNames[month - 1], style: style));
  }

  Widget sentLineChart() {
    initLineChart();

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(
            top: 30.0, left: 8.0, right: 8.0, bottom: 8.0),
        child: SizedBox(
          height: 300,
          child: LineChart(
            LineChartData(
              minX: _isAllYears
                  ? (lineChartBarData.isEmpty
                      ? 0.0
                      : lineChartBarData
                              .expand((l) => l.spots)
                              .map((s) => s.x)
                              .reduce((a, b) => a < b ? a : b) -
                          0.5)
                  : DateTime(context.watch<AppData>().statsYear)
                      .microsecondsSinceEpoch
                      .toDouble(),
              maxX: _isAllYears
                  ? (lineChartBarData.isEmpty
                      ? 1.0
                      : lineChartBarData
                              .expand((l) => l.spots)
                              .map((s) => s.x)
                              .reduce((a, b) => a > b ? a : b) +
                          0.5)
                  : DateTime(context.read<AppData>().statsYear + 1)
                      .microsecondsSinceEpoch
                      .toDouble(),
              minY: lineChartBarData.isEmpty
                  ? 0
                  : lineChartBarData
                      .expand((l) => l.spots)
                      .map((s) => s.y)
                      .reduce((a, b) => a < b ? a : b)
                      .floorToDouble()
                      .clamp(0.0, double.infinity),
              lineBarsData: lineChartBarData,
              lineTouchData: _isAllYears
                  ? LineTouchData(
                      handleBuiltInTouches: true,
                      touchTooltipData: LineTouchTooltipData(
                          getTooltipItems: (List<LineBarSpot> touchedSpots) {
                        return touchedSpots.map((_) => null).toList();
                      }),
                      touchCallback:
                          (FlTouchEvent event, LineTouchResponse? response) {
                        if (response?.lineBarSpots != null &&
                            response!.lineBarSpots!.isNotEmpty) {
                          setState(() {
                            _selectedYear = response.lineBarSpots![0].x.toInt();
                          });
                        }
                        if (event is FlTapUpEvent ||
                            event is FlLongPressEnd ||
                            event is FlPanCancelEvent ||
                            event is FlTapCancelEvent) {
                          setState(() {
                            _selectedYear = 0;
                          });
                        }
                      },
                    )
                  : LineTouchData(
                      handleBuiltInTouches: true,
                      touchTooltipData: LineTouchTooltipData(
                          getTooltipItems: (List<LineBarSpot> touchedSpots) {
                        return touchedSpots.map((_) => null).toList();
                      }),
                      touchCallback:
                          (FlTouchEvent event, LineTouchResponse? response) {
                        if (response?.lineBarSpots != null) {
                          if (response!.lineBarSpots!.isNotEmpty) {
                            setState(() {
                              selectedSession =
                                  DateTime.fromMicrosecondsSinceEpoch(
                                      response.lineBarSpots![0].x.toInt());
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
                  sideTitles: _isAllYears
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
                                      color: Colors.grey, fontSize: 12)),
                            );
                          },
                        )
                      : SideTitles(
                          showTitles: true,
                          interval:
                              const Duration(days: 1).inMicroseconds.toDouble(),
                          reservedSize: 30,
                          getTitlesWidget: bottomTitleWidgets,
                        ),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 48,
                      getTitlesWidget: (value, meta) {
                        if (value == meta.max &&
                            value.roundToDouble() != value) {
                          return const Text("");
                        }
                        final idx = value.toInt();
                        final String label;
                        if (_displayGradeSystem == ircraGradeSystem) {
                          label = idx.toString();
                        } else {
                          final gradeList = getBoulderingGradingSystemList(
                                  _displayGradeSystem)
                              .followedBy(getClimbingGradingSystemList(
                                  _displayGradeSystem))
                              .toList();
                          if (idx < 0 || idx >= gradeList.length) {
                            return const Text("");
                          }
                          label = gradeList[idx];
                        }
                        return Center(
                          child: Text(
                            label,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                          ),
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
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    List<TotalSent> filteredTotalSents = totalSentsPerMonth
        .where((ts) {
          if (_isAllYears) {
            return _selectedYear == 0 || ts.date.year == _selectedYear;
          }
          if (selectedSession != DateTime(0)) {
            return ts.date == selectedSession;
          } else {
            return true;
          }
        })
        .where((ts) => selectedActivities.contains(ts.activity))
        .toList();

    List<TotalSent> sumTotalSents = [];

    for (TotalSent totalSent in filteredTotalSents) {
      if (sumTotalSents.any((st) =>
          st.grade == totalSent.grade &&
          st.gradeSystem == totalSent.gradeSystem)) {
        TotalSent sumTotalSent = sumTotalSents.firstWhere((st) =>
            st.grade == totalSent.grade &&
            st.gradeSystem == totalSent.gradeSystem);
        totalSent.styleAmount.forEach((style, amount) {
          sumTotalSent.styleAmount
              .update(style, (value) => value + amount, ifAbsent: () => amount);
        });
      } else {
        sumTotalSents.add(totalSent.copyWith());
      }
    }

    return SizedBox(
      width: double.infinity,
      height: (sumTotalSents.isEmpty ? 200 : 300) +
          (distinctActivities.length > 1 ? 50 : 0) +
          (widget.showLineGraph ? 300 : 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  Align(
                    alignment: Alignment.center,
                    child: Text(
                      widget.name,
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: InfoButton(
                      title: "Sents Chart",
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              "Bar chart: Total sents per grade and grading system."),
                          SizedBox(height: 8),
                          Text(
                              "Each bar color represents a style (flash, sent, attempt, ...). Tap a style chip to show or hide it. You can also show or hide Bouldering/Climbing. All grades get converted to the most used grading system. Tap 'displayed as' to change the grade display system."),
                          SizedBox(height: 8),
                          Text("Line chart: Highest grade per timeframe."),
                          SizedBox(height: 8),
                          Text(
                              "Tap a point in the line chart to filter the bar chart to that session. Release to return to the full view."),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.showGradeSystemSelector)
                GestureDetector(
                  onTap: () => _showGradeSystemDialog(context),
                  child: Align(
                    alignment: Alignment.center,
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 12),
                        children: [
                          TextSpan(
                              text: "displayed as ",
                              style: TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.onSurface)),
                          TextSpan(
                            text: _displayGradeSystem,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.center,
                child: Text(
                  _displayText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8.0,
                runSpacing: 4.0,
                alignment: WrapAlignment.center,
                children: sumTotalSents
                    .expand((ts) => ts.styleAmount.keys)
                    .toSet()
                    .toList()
                    .map((style) {
                  final isSelected = selectedStyles.contains(style);
                  final color = styleToColor(style);
                  return GestureDetector(
                    onTap: () => toggleStyle(style),
                    child: Opacity(
                      opacity: isSelected ? 1.0 : 0.5,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            color: color,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            style,
                            style: const TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              distinctActivities.length > 1
                  ? Wrap(
                      spacing: 8.0,
                      runSpacing: 4.0,
                      alignment: WrapAlignment.center,
                      children: distinctActivities.map((activity) {
                        final isSelected =
                            selectedActivities.contains(activity);
                        return Opacity(
                          opacity: isSelected ? 1.0 : 0.5,
                          child: TextButton(
                            onPressed: () {
                              toggleActivity(activity);
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 0),
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(activity,
                                style: const TextStyle(fontSize: 10)),
                          ),
                        );
                      }).toList(),
                    )
                  : Container(),
              const SizedBox(height: 5),
              const SizedBox(height: 10),
              sumTotalSents.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Center(child: Text("no sents")),
                    )
                  : Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final chartWidth =
                              sumTotalSents.length * 30.0 > constraints.maxWidth
                                  ? sumTotalSents.length * 30.0
                                  : constraints.maxWidth;
                          return Scrollbar(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: chartWidth,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 30),
                                  child: BarChart(
                                    BarChartData(
                                      alignment: BarChartAlignment.center,
                                      groupsSpace: 20,
                                      minY: 0,
                                      barGroups:
                                          sentGraphChartData(sumTotalSents),
                                      barTouchData: BarTouchData(
                                        enabled: true,
                                        touchTooltipData: BarTouchTooltipData(
                                            getTooltipColor:
                                                (BarChartGroupData group) =>
                                                    Colors.transparent,
                                            tooltipPadding:
                                                const EdgeInsets.all(0),
                                            tooltipMargin: 1,
                                            direction: TooltipDirection.top,
                                            getTooltipItem: (group, groupIndex,
                                                rod, rodIndex) {
                                              final sum = group.barRods
                                                  .map((rod) => rod.toY
                                                      .round()
                                                      .toString())
                                                  .reduce((a, b) => "$a|$b");
                                              return BarTooltipItem(
                                                  sum, const TextStyle());
                                              // some clue about the RangeError bug in charts
                                              // seems to be general issues with fl chart
                                              // log("====================");
                                              //         log(groupIndex.toString());
                                              //     log(widget.totalSents.length.toString());
                                              // log("====================");
                                            }),
                                      ),
                                      borderData: FlBorderData(show: false),
                                      gridData: const FlGridData(show: false),
                                      titlesData: FlTitlesData(
                                        show: true,
                                        bottomTitles: AxisTitles(
                                          sideTitles: SideTitles(
                                            showTitles: true,
                                            getTitlesWidget: (value, meta) {
                                              final grade = sumTotalSents
                                                  .elementAt(value.toInt())
                                                  .grade;
                                              return Center(
                                                  child: Text(" $grade"));
                                            },
                                          ),
                                        ),
                                        leftTitles: const AxisTitles(
                                          sideTitles:
                                              SideTitles(showTitles: false),
                                        ),
                                        topTitles: const AxisTitles(
                                          sideTitles:
                                              SideTitles(showTitles: false),
                                        ),
                                        rightTitles: const AxisTitles(
                                          sideTitles:
                                              SideTitles(showTitles: false),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
              widget.showLineGraph ? sentLineChart() : Container()
            ],
          ),
        ),
      ),
    );
  }
}
