import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class GeneralBarChart extends StatefulWidget {
  final String text;
  final double height;
  final Map chartData;
  final Color barColor;
  final SideTitles titles;
  final Function(FlTouchEvent, BarTouchResponse?) onTapped;
  final bool showTapHint;

  /// Optional widget shown at the trailing edge of the title row (e.g. an
  /// [InfoButton] explaining the chart).
  final Widget? info;

  /// Number of fraction digits shown in the bar tooltips. When null the value
  /// is rounded to a whole number (default, suitable for counts).
  final int? tooltipFractionDigits;

  /// Open scrolled to the right end, where time series have their newest
  /// entries. Turn off for charts sorted by amount, whose top entries are on
  /// the left.
  final bool scrollToEnd;

  const GeneralBarChart(
    this.text,
    this.height,
    this.chartData,
    this.barColor,
    this.titles,
    this.onTapped, {
    super.key,
    this.showTapHint = false,
    this.info,
    this.tooltipFractionDigits,
    this.scrollToEnd = true,
  });

  @override
  State<GeneralBarChart> createState() => _GeneralBarChartState();
}

class _GeneralBarChartState extends State<GeneralBarChart> {
  late TransformationController _transformationController;
  late ScrollController _scrollBarController;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _scrollBarController = ScrollController();
    _scrollToNewest();
  }

  @override
  void didUpdateWidget(covariant GeneralBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // e.g. year switched: the state is reused, so jump again
    if (oldWidget.chartData.length != widget.chartData.length) {
      _scrollToNewest();
    }
  }

  /// Show the most recent entries (right end) first, see [scrollToEnd].
  void _scrollToNewest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollBarController.hasClients) {
        _scrollBarController.jumpTo(widget.scrollToEnd
            ? _scrollBarController.position.maxScrollExtent
            : 0);
      }
    });
  }

  List<BarChartGroupData> generalGraphChartData(Map chartData) {
    var barChartData = <BarChartGroupData>[];
    int count = 0;

    chartData.forEach((key, value) {
      barChartData.add(
        BarChartGroupData(
          x: count++,
          showingTooltipIndicators: [0],
          barRods: [
            BarChartRodData(
              borderRadius: BorderRadius.zero,
              toY: value.toDouble(),
              width: 8,
              color: widget.barColor,
            ),
          ],
        ),
      );
    });
    return barChartData;
  }

  // transformationConfig: FlTransformationConfig(
  //   scaleAxis: FlScaleAxis.horizontal,
  //   minScale: 1.0,
  //   maxScale: 25.0,
  //   panEnabled: true,
  //   scaleEnabled: true,
  //   transformationController: _transformationController,
  // ),

  // groupsSpace: 14,

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    widget.text,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  if (widget.info != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: widget.info!,
                    ),
                ],
              ),
              if (widget.showTapHint) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.ads_click,
                        size: 14,
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      "Tap a bar for details",
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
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
                        width: widget.chartData.length * 24.0,
                        height: widget.height - 120,
                        child: BarChart(
                          BarChartData(
                            alignment: BarChartAlignment.start,
                            maxY: widget.chartData.values.isEmpty
                                ? 10
                                : widget.chartData.values.fold<double>(
                                    0,
                                    (max, value) =>
                                        (value as num).toDouble() > max
                                            ? (value).toDouble()
                                            : max),
                            minY: 0,
                            barGroups: generalGraphChartData(widget.chartData),
                            barTouchData: BarTouchData(
                              enabled: true,
                              touchCallback: widget.onTapped,
                              touchTooltipData: BarTouchTooltipData(
                                getTooltipColor: (BarChartGroupData group) =>
                                    Colors.transparent,
                                tooltipPadding: const EdgeInsets.all(0),
                                tooltipMargin: 8,
                                getTooltipItem:
                                    (group, groupIndex, rod, rodIndex) =>
                                        BarTooltipItem(
                                  widget.tooltipFractionDigits == null
                                      ? rod.toY.round().toString()
                                      : rod.toY.toStringAsFixed(
                                          widget.tooltipFractionDigits!),
                                  const TextStyle(),
                                ),
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            gridData: const FlGridData(show: false),
                            titlesData: FlTitlesData(
                              show: true,
                              bottomTitles:
                                  AxisTitles(sideTitles: widget.titles),
                              leftTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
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
    _scrollBarController.dispose();
    super.dispose();
  }
}
