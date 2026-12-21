// agent coded

import 'package:flutter/material.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/models/core_importedactivity.dart';
import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/models/core_mapposition.dart';
import 'package:nextcolor/models/core_session.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';

/// Preview/confirm screen for a Garmin activity parsed from a FIT file.
/// Lets the user adjust the activity type, date/time, location name and
/// exertion before saving the built [Session] via [Sessions.addSessionFB].
class ImportActivityScreen extends StatefulWidget {
  final ImportedActivity imported;

  const ImportActivityScreen(this.imported, {super.key});

  @override
  State<ImportActivityScreen> createState() => _ImportActivityScreenState();
}

class _ImportActivityScreenState extends State<ImportActivityScreen> {
  final _activityTypeController = TextEditingController();
  late DateTime _dateTime;
  double? _exertionLevel;
  bool _saving = false;

  final Location _location = Location("");
  final _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _activityTypeController.text = widget.imported.defaultActivityType;
    _activityTypeController.addListener(() => setState(() {}));
    _dateTime = widget.imported.startTime;
    _resolveLocation();
  }

  @override
  void dispose() {
    _activityTypeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _resolveLocation() async {
    if (!widget.imported.hasStartPosition) return;
    final position =
        MapPosition(widget.imported.startLat!, widget.imported.startLng!);
    _location.mapPosition = position;
    final place = await getPlacemarkFromOpenStreetMap(position);
    if (place != null && mounted) {
      _location.setFromPlaces(place);
      _nameController.text = _location.name;
      setState(() {});
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _dateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
    );
    setState(() {
      _dateTime = DateTime(date.year, date.month, date.day,
          time?.hour ?? _dateTime.hour, time?.minute ?? _dateTime.minute);
    });
  }

  String get _activityType => _activityTypeController.text.trim().isEmpty
      ? widget.imported.defaultActivityType
      : _activityTypeController.text.trim();

  void _save() {
    final activityType = _activityType;
    final session = widget.imported
        .toSession(activityType: activityType, exertionLevel: _exertionLevel);
    session.date = _dateTime;
    _location.name = _nameController.text.trim();
    session.location = _location;

    setState(() => _saving = true);
    context.read<Sessions>().addSessionFB(session);
    Navigator.of(context).pop(true);
  }

  String _formatDuration(double seconds) {
    final total = seconds.round();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m ${s}s';
  }

  String _formatPace(double pace) {
    final m = pace.floor();
    final s = ((pace - m) * 60).round();
    return '$m:${s.toString().padLeft(2, '0')} min/km';
  }

  Widget _metricRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.imported;
    final pace = a.paceMinPerKm;
    final alreadyImported = !_saving &&
        context.watch<Sessions>().activityExistsAt(_activityType, _dateTime);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text("Import activity")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (alreadyImported) ...[
            Card(
              color: colors.errorContainer,
              child: ListTile(
                leading: Icon(Icons.warning_amber_rounded,
                    color: colors.onErrorContainer),
                title: Text("Possibly already imported",
                    style: TextStyle(color: colors.onErrorContainer)),
                subtitle: Text(
                    "A session with this activity at the same date and time already exists.",
                    style: TextStyle(color: colors.onErrorContainer)),
              ),
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _activityTypeController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: "Activity type",
              helperText: "Taken from the FIT file — edit if needed",
              prefixIcon: Icon(Icons.directions_run),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.event),
              title: const Text("Date & time"),
              subtitle: Text(
                  "${_dateTime.year}-${_dateTime.month.toString().padLeft(2, '0')}-"
                  "${_dateTime.day.toString().padLeft(2, '0')}  "
                  "${_dateTime.hour.toString().padLeft(2, '0')}:"
                  "${_dateTime.minute.toString().padLeft(2, '0')}"),
              trailing: const Icon(Icons.edit),
              onTap: _pickDate,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: "Location name",
              prefixIcon: Icon(Icons.place_outlined),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  if (a.hasDistance)
                    _metricRow(Icons.straighten, "Distance",
                        "${a.distanceKm.toStringAsFixed(2)} km"),
                  _metricRow(Icons.timer_outlined, "Duration",
                      _formatDuration(a.durationSeconds)),
                  if (a.hasDistance && a.usesSpeed && a.speedKmh != null)
                    _metricRow(Icons.speed, "Speed",
                        "${a.speedKmh!.toStringAsFixed(1)} km/h")
                  else if (a.hasDistance && !a.usesSpeed && pace != null)
                    _metricRow(Icons.speed, "Pace", _formatPace(pace)),
                  if (a.hasDistance && a.elevationGainMeters != null)
                    _metricRow(Icons.terrain, "Elevation gain",
                        "${a.elevationGainMeters!.round()} m"),
                  if (a.avgHeartRate != null)
                    _metricRow(Icons.favorite_border, "Avg heart rate",
                        "${a.avgHeartRate} bpm"),
                  if (a.maxHeartRate != null)
                    _metricRow(Icons.favorite, "Max heart rate",
                        "${a.maxHeartRate} bpm"),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(_exertionLevel != null
              ? "Exertion: ${borgCR10[_exertionLevel!.toInt() - 1]}"
              : "Exertion: (not set)"),
          Slider(
            value: _exertionLevel ?? 1,
            min: 1,
            max: 10,
            divisions: 9,
            label: _exertionLevel != null
                ? borgCR10[_exertionLevel!.toInt() - 1]
                : null,
            activeColor: _exertionLevel != null ? null : Colors.grey,
            onChanged: (value) => setState(() => _exertionLevel = value),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save),
            label: const Text("Save"),
          ),
        ],
      ),
    );
  }
}
