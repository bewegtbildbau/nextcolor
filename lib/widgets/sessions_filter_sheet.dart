import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum SessionSortOrder {
  newestFirst,
  oldestFirst,
  highestSent,
}

class SessionFilters {
  DateTime? dateFrom;
  DateTime? dateTo;
  double durationMin;
  double durationMax;
  bool includeDurationNotSet;
  double exertionMin;
  double exertionMax;
  bool includeExertionNotSet;
  Set<String> locationTypes;
  Set<String> sentTypes;
  Set<String> activities;
  Set<String> workouts;
  Set<String> exercises;
  SessionSortOrder sortOrder;

  SessionFilters({
    this.dateFrom,
    this.dateTo,
    this.durationMin = 0,
    this.durationMax = double.maxFinite,
    this.includeDurationNotSet = true,
    this.exertionMin = 1,
    this.exertionMax = 10,
    this.includeExertionNotSet = true,
    Set<String>? locationTypes,
    Set<String>? sentTypes,
    Set<String>? activities,
    Set<String>? workouts,
    Set<String>? exercises,
    this.sortOrder = SessionSortOrder.newestFirst,
  })  : locationTypes = locationTypes ?? {},
        sentTypes = sentTypes ?? {},
        activities = activities ?? {},
        workouts = workouts ?? {},
        exercises = exercises ?? {};

  int get activeCount {
    int n = 0;
    if (dateFrom != null || dateTo != null) n++;
    if (durationMin > 0 ||
        durationMax < double.maxFinite ||
        !includeDurationNotSet) {
      n++;
    }
    if (exertionMin > 1 || exertionMax < 10 || !includeExertionNotSet) n++;
    if (locationTypes.isNotEmpty) n++;
    if (sentTypes.isNotEmpty) n++;
    if (activities.isNotEmpty) n++;
    if (workouts.isNotEmpty) n++;
    if (exercises.isNotEmpty) n++;
    return n;
  }

  SessionFilters withResetFilters() => SessionFilters(sortOrder: sortOrder);

  SessionFilters deepCopy() => SessionFilters(
        dateFrom: dateFrom,
        dateTo: dateTo,
        durationMin: durationMin,
        durationMax: durationMax,
        includeDurationNotSet: includeDurationNotSet,
        exertionMin: exertionMin,
        exertionMax: exertionMax,
        includeExertionNotSet: includeExertionNotSet,
        locationTypes: Set.from(locationTypes),
        sentTypes: Set.from(sentTypes),
        activities: Set.from(activities),
        workouts: Set.from(workouts),
        exercises: Set.from(exercises),
        sortOrder: sortOrder,
      );
}

class SessionsFilterSheet extends StatefulWidget {
  final SessionFilters initialFilters;
  final double maxDuration;
  final List<String> availableLocationTypes;
  final List<String> availableSentTypes;
  final List<String> availableActivities;
  final List<String> availableWorkouts;
  final List<String> availableExercises;
  final ValueChanged<SessionFilters> onChanged;

  const SessionsFilterSheet({
    super.key,
    required this.initialFilters,
    required this.maxDuration,
    required this.availableLocationTypes,
    required this.availableSentTypes,
    required this.availableActivities,
    required this.availableWorkouts,
    required this.availableExercises,
    required this.onChanged,
  });

  @override
  State<SessionsFilterSheet> createState() => _SessionsFilterSheetState();
}

class _SessionsFilterSheetState extends State<SessionsFilterSheet> {
  late SessionFilters _f;
  final _dateFormatter = DateFormat('yyyy-MM-dd');

  @override
  void initState() {
    super.initState();
    _f = widget.initialFilters.deepCopy();
  }

  void _update(void Function() fn) {
    setState(fn);
    widget.onChanged(_f);
  }

  bool _isPresetSelected(DateTime presetFrom) {
    if (_f.dateFrom == null || _f.dateTo != null) return false;
    return _f.dateFrom!.year == presetFrom.year &&
        _f.dateFrom!.month == presetFrom.month &&
        _f.dateFrom!.day == presetFrom.day;
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Text(title),
      );

  String _sortLabel(SessionSortOrder order) => switch (order) {
        SessionSortOrder.newestFirst => 'Newest',
        SessionSortOrder.oldestFirst => 'Oldest',
        SessionSortOrder.highestSent => 'Best sent',
      };

  @override
  Widget build(BuildContext context) {
    final effectiveMax = widget.maxDuration > 0 ? widget.maxDuration : 12.0;
    final sliderEnd =
        (_f.durationMax >= double.maxFinite ? effectiveMax : _f.durationMax)
            .clamp(0.0, effectiveMax);
    final sliderStart = _f.durationMin.clamp(0.0, sliderEnd);

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withAlpha(80),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Sort', style: Theme.of(context).textTheme.bodyLarge),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                alignment: WrapAlignment.start,
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final order in SessionSortOrder.values)
                    ChoiceChip(
                      label: Text(_sortLabel(order)),
                      selected: _f.sortOrder == order,
                      onSelected: (_) => _update(() => _f.sortOrder = order),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Filters', style: Theme.of(context).textTheme.bodyLarge),
                  TextButton(
                    onPressed: () => _update(() => _f = _f.withResetFilters()),
                    child: const Text('Reset filters'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                children: [
                  _sectionTitle('Date range'),
                  Wrap(
                    alignment: WrapAlignment.start,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _datePreset('7 days',
                          DateTime.now().subtract(const Duration(days: 7))),
                      _datePreset('30 days',
                          DateTime.now().subtract(const Duration(days: 30))),
                      _datePreset(
                          'This year', DateTime(DateTime.now().year, 1, 1)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _dateButton(isFrom: true),
                      const SizedBox(
                        width: 8,
                      ),
                      const Text("to"),
                      const SizedBox(
                        width: 8,
                      ),
                      _dateButton(isFrom: false),
                      if (_f.dateFrom != null || _f.dateTo != null)
                        IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          iconSize: 20,
                          padding: EdgeInsets.zero,
                          constraints:
                              const BoxConstraints(minWidth: 32, minHeight: 32),
                          onPressed: () => _update(() {
                            _f.dateFrom = null;
                            _f.dateTo = null;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _sectionTitle('Duration'),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Include sessions without duration'),
                    value: _f.includeDurationNotSet,
                    onChanged: (v) =>
                        _update(() => _f.includeDurationNotSet = v),
                  ),
                  RangeSlider(
                    values: RangeValues(sliderStart, sliderEnd),
                    min: 0,
                    max: effectiveMax,
                    divisions: (effectiveMax * 4).round().clamp(1, 200),
                    labels: RangeLabels(
                      '${sliderStart.toStringAsFixed(1)}h',
                      _f.durationMax >= double.maxFinite
                          ? 'max'
                          : '${sliderEnd.toStringAsFixed(1)}h',
                    ),
                    onChanged: (v) => _update(() {
                      _f.durationMin = v.start;
                      _f.durationMax =
                          v.end >= effectiveMax ? double.maxFinite : v.end;
                    }),
                  ),
                  const SizedBox(height: 16),
                  _sectionTitle('Exertion (Borg CR10)'),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Include sessions without exertion'),
                    value: _f.includeExertionNotSet,
                    onChanged: (v) =>
                        _update(() => _f.includeExertionNotSet = v),
                  ),
                  RangeSlider(
                    values: RangeValues(_f.exertionMin, _f.exertionMax),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    labels: RangeLabels(
                      _f.exertionMin.toInt().toString(),
                      _f.exertionMax.toInt().toString(),
                    ),
                    onChanged: (v) => _update(() {
                      _f.exertionMin = v.start;
                      _f.exertionMax = v.end;
                    }),
                  ),
                  const SizedBox(height: 16),
                  if (widget.availableLocationTypes.isNotEmpty) ...[
                    _sectionTitle('Location type'),
                    Wrap(
                      alignment: WrapAlignment.start,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final type in widget.availableLocationTypes)
                          FilterChip(
                            label: Text(type),
                            selected: _f.locationTypes.contains(type),
                            onSelected: (v) => _update(() => v
                                ? _f.locationTypes.add(type)
                                : _f.locationTypes.remove(type)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (widget.availableSentTypes.isNotEmpty) ...[
                    _sectionTitle('Sent types'),
                    Wrap(
                      alignment: WrapAlignment.start,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final type in widget.availableSentTypes)
                          FilterChip(
                            label: Text(type),
                            selected: _f.sentTypes.contains(type),
                            onSelected: (v) => _update(() => v
                                ? _f.sentTypes.add(type)
                                : _f.sentTypes.remove(type)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (widget.availableActivities.isNotEmpty) ...[
                    _sectionTitle('Activities'),
                    Wrap(
                      alignment: WrapAlignment.start,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final activity in widget.availableActivities)
                          FilterChip(
                            label: Text(activity),
                            selected: _f.activities.contains(activity),
                            onSelected: (v) => _update(() => v
                                ? _f.activities.add(activity)
                                : _f.activities.remove(activity)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (widget.availableWorkouts.isNotEmpty) ...[
                    _sectionTitle('Workouts'),
                    Wrap(
                      alignment: WrapAlignment.start,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final workout in widget.availableWorkouts)
                          FilterChip(
                            label: Text(workout),
                            selected: _f.workouts.contains(workout),
                            onSelected: (v) => _update(() => v
                                ? _f.workouts.add(workout)
                                : _f.workouts.remove(workout)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (widget.availableExercises.isNotEmpty) ...[
                    _sectionTitle('Exercises'),
                    Wrap(
                      alignment: WrapAlignment.start,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final exercise in widget.availableExercises)
                          FilterChip(
                            label: Text(exercise),
                            selected: _f.exercises.contains(exercise),
                            onSelected: (v) => _update(() => v
                                ? _f.exercises.add(exercise)
                                : _f.exercises.remove(exercise)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _datePreset(String label, DateTime presetFrom) {
    final selected = _isPresetSelected(presetFrom);
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => _update(() {
        if (selected) {
          _f.dateFrom = null;
        } else {
          _f.dateFrom = presetFrom;
          _f.dateTo = null;
        }
      }),
    );
  }

  Widget _dateButton({required bool isFrom}) {
    bool isSelected = isFrom ? _f.dateFrom != null : _f.dateTo != null;
    final date = isFrom ? _f.dateFrom : _f.dateTo;
    final label = isFrom
        ? (date != null ? _dateFormatter.format(date) : 'any')
        : (date != null ? _dateFormatter.format(date) : 'any');
    return FilterChip(
      selected: isSelected,
      onSelected: (bool selected) async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date ??
              (isFrom
                  ? DateTime.now().subtract(const Duration(days: 30))
                  : DateTime.now()),
          firstDate: DateTime(2000),
          lastDate: DateTime.now(),
        );
        if (picked != null) {
          _update(() => isFrom ? _f.dateFrom = picked : _f.dateTo = picked);
        }
      },
      label: Text(label, overflow: TextOverflow.ellipsis),
    );
  }
}
