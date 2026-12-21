import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_design.dart';
import 'package:nextcolor/providers/provider_appdata.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/widgets/info_button.dart';
import 'package:provider/provider.dart';

class ExerciseChart extends StatefulWidget {
  final double height;
  final String name;
  final int? year;
  final ScrollController? externalScrollController;

  final bool fromActivity;

  const ExerciseChart(
    this.height,
    this.name, {
    super.key,
    this.year,
    this.externalScrollController,
    this.fromActivity = false,
  });

  @override
  State<ExerciseChart> createState() => _ExerciseChartState();
}

class _ExerciseChartState extends State<ExerciseChart> {
  late TransformationController _transformationController;
  late ScrollController _scrollBarController;

  late final List<LineChartBarData> exerciseBarData = [];

  late final List<String> fieldNames = [];

  /// Per line in [exerciseBarData]: whether its values are times in seconds.
  late final List<bool> _isTime = [];

  /// Indices into [exerciseBarData] of the fields toggled off in the legend.
  final Set<int> _hiddenFields = {};

  /// When true, each field is scaled to its own min–max range (0–100) so
  /// fields with very different magnitudes can be compared in one chart.
  bool _normalized = false;

  late Map<ChartFieldKey, List<Map<int, double>>> fieldData = {};
  late final double chartMinX;
  late final double chartMaxX;
  late final double _chartWidth;
  late final List<VerticalLine> _yearLines;
  late final int _distinctDateCount;

  List<Widget> _touchTitles = [];
  Widget _touchDate = const Text(" ");

  bool _isInteracting = false;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _scrollBarController =
        widget.externalScrollController ?? ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollBarController.hasClients) {
        _scrollBarController
            .jumpTo(_scrollBarController.position.maxScrollExtent);
      }
    });

    double minX = double.infinity;
    double maxX = 0;
    final statsYear = widget.year ?? context.read<AppData>().statsYear;
    final allYears = statsYear == 0;

    fieldData = widget.fromActivity
        ? context.read<Sessions>().activityFieldData(statsYear, widget.name)
        : context.read<Sessions>().exerciseData(statsYear, widget.name);

    int i = 0;

    fieldData.forEach((key, points) {
      List<FlSpot> spots = [];

      fieldNames.add(key.name.replaceAll('_', ' '));
      _isTime.add(key.isTime);

      for (var point in points) {
        if (point.keys.first < minX) minX = point.keys.first.toDouble();
        if (point.keys.first > maxX) maxX = point.keys.first.toDouble();
        spots.add(FlSpot(point.keys.first.toDouble(), point.values.first));
      }

      exerciseBarData.add(LineChartBarData(
        isCurved: true,
        curveSmoothness: 0,
        color: graphColors[i],
        barWidth: 2,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: true),
        belowBarData: BarAreaData(show: false),
        spots: spots,
      ));

      i++;
    });

    // times in seconds and plain numbers rarely share a useful scale
    _normalized = _isTime.contains(true) && exerciseBarData.length > 1;

    _distinctDateCount = exerciseBarData
        .expand((bar) => bar.spots.map((s) => s.x))
        .toSet()
        .length;

    if (allYears && minX != double.infinity) {
      final firstDate = DateTime.fromMicrosecondsSinceEpoch(minX.toInt());
      final lastDate = DateTime.fromMicrosecondsSinceEpoch(maxX.toInt());
      final firstYear = firstDate.year;
      final lastYear = lastDate.year;
      final numYears = lastYear - firstYear + 1;
      chartMinX = DateTime(firstDate.year, firstDate.month)
          .microsecondsSinceEpoch
          .toDouble();
      chartMaxX = DateTime(lastDate.year, lastDate.month + 2)
          .microsecondsSinceEpoch
          .toDouble();
      final totalMonths = (lastDate.year - firstDate.year) * 12 +
          (lastDate.month - firstDate.month) +
          1;
      _chartWidth = 800.0 * (totalMonths + 1) / 12;
      _yearLines = List.generate(numYears - 1, (idx) {
        final boundaryYear = firstYear + idx + 1;
        final boundaryX =
            DateTime(boundaryYear).microsecondsSinceEpoch.toDouble();
        return VerticalLine(
          x: boundaryX,
          color: Colors.grey.withValues(alpha: 0.5),
          strokeWidth: 1,
          label: VerticalLineLabel(
            show: true,
            alignment: Alignment.topRight,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
            labelResolver: (_) => ' $boundaryYear',
          ),
        );
      });
    } else if (minX != double.infinity) {
      final firstDate = DateTime.fromMicrosecondsSinceEpoch(minX.toInt());
      final lastDate = DateTime.fromMicrosecondsSinceEpoch(maxX.toInt());
      chartMinX = DateTime(firstDate.year, firstDate.month)
          .microsecondsSinceEpoch
          .toDouble();
      chartMaxX = DateTime(lastDate.year, lastDate.month + 2)
          .microsecondsSinceEpoch
          .toDouble();
      final totalMonths = lastDate.month - firstDate.month + 1;
      _chartWidth = 800.0 * (totalMonths + 1) / 12;
      _yearLines = [];
    } else {
      chartMinX = DateTime(statsYear).microsecondsSinceEpoch.toDouble();
      chartMaxX = DateTime(statsYear + 1).microsecondsSinceEpoch.toDouble();
      _chartWidth = 800.0;
      _yearLines = [];
    }
  }

  /// Y-axis range covering only the fields that are not hidden.
  (double, double) _visibleYRange() {
    if (_normalized) return (0, 100);
    double minY = double.infinity;
    double maxY = 0;
    for (var i = 0; i < exerciseBarData.length; i++) {
      if (_hiddenFields.contains(i)) continue;
      for (final spot in exerciseBarData[i].spots) {
        if (spot.y < minY) minY = spot.y;
        if (spot.y > maxY) maxY = spot.y;
      }
    }
    if (minY == double.infinity) minY = 0;
    // no data or a single value: keep a non-zero range for the axis
    return (minY, maxY > minY ? maxY : minY + 1);
  }

  /// Whether every visible line holds times, so the y-axis shows times.
  bool _visibleAllTime() {
    var any = false;
    for (var i = 0; i < exerciseBarData.length; i++) {
      if (_hiddenFields.contains(i)) continue;
      if (!_isTime[i]) return false;
      any = true;
    }
    return any;
  }

  /// A y-axis step for a range of [seconds] that falls on round times.
  static double _timeInterval(double seconds) {
    const steps = [1, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600];
    for (final step in steps) {
      if (seconds / step <= 6) return step.toDouble();
    }
    return (seconds / 6 / 3600).ceil() * 3600.0;
  }

  /// [seconds] as "m:ss" or "h:mm:ss"; "h:mm" when [withSeconds] is false.
  static String _formatSeconds(double seconds, {bool withSeconds = true}) {
    final total = seconds.round();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    if (h == 0) return "$m:$s";
    final mm = m.toString().padLeft(2, '0');
    return withSeconds ? "$h:$mm:$s" : "$h:$mm";
  }

  /// The actual value of field [index] as shown when a point is tapped.
  String _formatValue(int index, double value) {
    return _isTime[index] ? _formatSeconds(value) : value.toString();
  }

  /// The line for field [index] as drawn: hidden fields are not shown and,
  /// in normalized mode, values are mapped onto 0–100 of the field's range.
  LineChartBarData _displayBar(int index) {
    final bar = exerciseBarData[index];
    final hidden = _hiddenFields.contains(index);
    if (!_normalized || bar.spots.isEmpty) return bar.copyWith(show: !hidden);

    final ys = bar.spots.map((s) => s.y);
    final min = ys.reduce((a, b) => a < b ? a : b);
    final range = ys.reduce((a, b) => a > b ? a : b) - min;
    return bar.copyWith(
      show: !hidden,
      spots: [
        for (final s in bar.spots)
          // a constant field is drawn through the middle
          FlSpot(s.x, range == 0 ? 50 : (s.y - min) / range * 100),
      ],
    );
  }

  void _toggleNormalized() {
    setState(() {
      _normalized = !_normalized;
      _touchTitles = [];
      _touchDate = const Text(" ");
    });
  }

  void _toggleField(int index) {
    setState(() {
      if (!_hiddenFields.remove(index)) _hiddenFields.add(index);
      _touchTitles = [];
      _touchDate = const Text(" ");
    });
  }

  Widget _legendItem(int index) {
    final hidden = _hiddenFields.contains(index);
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () => _toggleField(index),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Text.rich(
          TextSpan(children: [
            if (_isTime[index])
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: Icon(Icons.timer_outlined,
                      size: 14,
                      color: hidden ? Colors.grey : graphColors[index]),
                ),
              ),
            TextSpan(text: fieldNames[index]),
          ]),
          style: TextStyle(color: hidden ? Colors.grey : graphColors[index]),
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

    if (DateTime.fromMicrosecondsSinceEpoch(value.toInt()).day != 1) {
      return SideTitleWidget(meta: meta, child: Container());
    }

    // Ensure we don't show a label for the very end of the year if it wraps to next year's Jan
    if (value >= chartMaxX) {
      return SideTitleWidget(meta: meta, child: Container());
    }

    return SideTitleWidget(
        meta: meta, child: Text(monthNames[month - 1], style: style));
  }

  @override
  Widget build(BuildContext context) {
    var (chartMinY, chartMaxY) = _visibleYRange();
    // In normalized mode the axis values are percentages of each field's own
    // range, which mean nothing across fields, so the labels are hidden.
    final showYTitles = !_normalized;
    // a time axis is labeled in round times instead of seconds
    final timeAxis = !_normalized && _visibleAllTime();
    final double? yInterval =
        timeAxis ? _timeInterval(chartMaxY - chartMinY) : null;
    if (yInterval != null) {
      chartMinY = (chartMinY / yInterval).floorToDouble() * yInterval;
      chartMaxY = (chartMaxY / yInterval).ceilToDouble() * yInterval;
    }
    Widget yTitle(double value, TitleMeta meta) => Text(timeAxis
        ? _formatSeconds(value, withSeconds: yInterval! < 60)
        : value.toInt().toString());
    final double yReservedSize = timeAxis ? 50 : 38;
    return SizedBox(
      width: double.infinity,
      height: widget.height,
      // padding: const EdgeInsets.only(top: 20.0, left: 20.0, right: 20.0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (widget.name.isNotEmpty)
                    Expanded(
                      child: Text(
                        widget.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    if (exerciseBarData.length > 1)
                      IconButton(
                        isSelected: _normalized,
                        icon: const Icon(Icons.height),
                        tooltip: _normalized
                            ? "Show actual values"
                            : "Scale each field to fill the chart",
                        visualDensity: VisualDensity.compact,
                        onPressed: _toggleNormalized,
                      ),
                    const InfoButton(
                      title: "Field Chart",
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              "Each colored line tracks a different field (e.g. sets, reps, weight, distance) over time."),
                          SizedBox(height: 8),
                          Text(
                              "The legend at the top shows which color corresponds to which field. Tap a field in the legend to hide or show its line."),
                          SizedBox(height: 8),
                          Text(
                              "Tap a point in the chart to see the exact value and date above the chart."),
                          SizedBox(height: 8),
                          Text.rich(TextSpan(children: [
                            TextSpan(text: "Fields marked with "),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Icon(Icons.timer_outlined, size: 16),
                            ),
                            TextSpan(
                                text:
                                    " are times. When they are shown together with other fields, the chart starts scaled."),
                          ])),
                          SizedBox(height: 8),
                          Text.rich(TextSpan(children: [
                            TextSpan(text: "The "),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Icon(Icons.height, size: 16),
                            ),
                            TextSpan(
                                text:
                                    " button scales each field to fill the chart height, so fields with very different values can be compared. The axis values are hidden then, but tapping a point still shows the actual values."),
                          ])),
                        ],
                      ),
                    ),
                  ]),
                ],
              ),
              Column(
                children: [
                  if (fieldNames.isNotEmpty)
                    Align(
                      alignment: Alignment.topLeft,
                      child: Wrap(
                        spacing: 6.0,
                        children: [
                          for (var i = 0; i < fieldNames.length; i++)
                            _legendItem(i)
                        ],
                      ),
                    ),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Align(
                          alignment: Alignment.topLeft,
                          child: Wrap(
                            spacing: 8.0,
                            children: _touchTitles,
                          ),
                        ),
                        _touchDate
                      ]),
                ],
              ),
              const SizedBox(height: 10),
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
                        width: _chartWidth,
                        height: widget.height - 120,
                        child: fieldData.isNotEmpty
                            ? LineChart(
                                key: ValueKey(widget.name),
                                // Reset state when exercise changes
                                LineChartData(
                                  maxY: chartMaxY,
                                  minY: chartMinY,
                                  maxX: chartMaxX,
                                  minX: chartMinX,
                                  extraLinesData: ExtraLinesData(
                                    verticalLines: _yearLines,
                                  ),
                                  borderData: FlBorderData(
                                    show: false,
                                  ),
                                  gridData: FlGridData(
                                    show: true,
                                    drawVerticalLine: false,
                                    horizontalInterval: yInterval,
                                  ),
                                  titlesData: FlTitlesData(
                                    show: true,
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        interval: const Duration(days: 1)
                                            .inMicroseconds
                                            .toDouble(),
                                        reservedSize: 30,
                                        getTitlesWidget: bottomTitleWidgets,
                                      ),
                                    ),
                                    leftTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                      showTitles: showYTitles,
                                      interval: yInterval,
                                      getTitlesWidget: yTitle,
                                      reservedSize: yReservedSize,
                                    )),
                                    topTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    rightTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: showYTitles &&
                                            _distinctDateCount > 1,
                                        interval: yInterval,
                                        getTitlesWidget: yTitle,
                                        reservedSize: yReservedSize,
                                      ),
                                    ),
                                  ),
                                  lineBarsData: [
                                    for (var i = 0;
                                        i < exerciseBarData.length;
                                        i++)
                                      _displayBar(i),
                                  ],
                                  lineTouchData: LineTouchData(
                                    enabled: true,
                                    touchTooltipData: LineTouchTooltipData(
                                      getTooltipItems:
                                          (List<LineBarSpot> touchedBarSpots) {
                                        return touchedBarSpots.map((barSpot) {
                                          return null;
                                        }).toList();
                                      },
                                    ),
                                    touchCallback: (FlTouchEvent event,
                                        LineTouchResponse? response) {
                                      if (response?.lineBarSpots != null) {
                                        if (response!
                                            .lineBarSpots!.isNotEmpty) {
                                          // Sort touchedBarSpots based on the order in exerciseBarData
                                          response.lineBarSpots!.sort((a, b) =>
                                              a.barIndex.compareTo(b.barIndex));

                                          setState(() {
                                            _touchTitles =
                                                response.lineBarSpots!
                                                    .map((barSpot) => Text(
                                                          // actual value, also in normalized mode
                                                          _formatValue(
                                                              barSpot.barIndex,
                                                              exerciseBarData[
                                                                      barSpot
                                                                          .barIndex]
                                                                  .spots[barSpot
                                                                      .spotIndex]
                                                                  .y),
                                                          style: TextStyle(
                                                            color: barSpot.bar
                                                                    .color ??
                                                                Colors.black,
                                                          ),
                                                        ))
                                                    .toList();
                                            _touchDate = Text(
                                              "${DateTime.fromMicrosecondsSinceEpoch(response.lineBarSpots!.first.x.toInt()).year.toString()}-"
                                              "${DateTime.fromMicrosecondsSinceEpoch(response.lineBarSpots!.first.x.toInt()).month.toString().padLeft(2, '0')}-"
                                              "${DateTime.fromMicrosecondsSinceEpoch(response.lineBarSpots!.first.x.toInt()).day.toString().padLeft(2, '0')}"
                                              // '${DateTime.fromMicrosecondsSinceEpoch(touchedBarSpots.first.x.toInt()).day}.${DateTime.fromMicrosecondsSinceEpoch(touchedBarSpots.first.x.toInt()).month}.${DateTime.fromMicrosecondsSinceEpoch(touchedBarSpots.first.x.toInt()).year}'
                                              ,
                                            );
                                            _isInteracting = true;
                                          });
                                        } else if (_isInteracting) {
                                          setState(() {
                                            _touchTitles = [];
                                            _touchDate = const Text(" ");
                                          });
                                        }
                                      }
                                      if (event is FlTapUpEvent ||
                                          event is FlLongPressEnd ||
                                          event is FlPanCancelEvent ||
                                          event is FlTapCancelEvent) {
                                        setState(() {
                                          _isInteracting = false;
                                          _touchTitles = [];
                                          _touchDate = const Text(" ");
                                        });
                                      }
                                    },
                                  ),
                                ),
                              )
                            : Container(),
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
  void dispose() {
    _transformationController.dispose();
    if (widget.externalScrollController == null) {
      _scrollBarController.dispose();
    }
    super.dispose();
  }
}
