// agent coded

import 'package:flutter/material.dart';
import 'package:nextcolor/models/core_importedactivity.dart';
import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/models/core_mapposition.dart';
import 'package:nextcolor/providers/provider_sessions.dart';
import 'package:nextcolor/utils/file_helper.dart';
import 'package:nextcolor/utils/fit_parser.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:provider/provider.dart';

enum _EntryStatus { ready, duplicate, error, imported }

class _BulkEntry {
  final String fileName;
  final ImportedActivity? activity;
  final String? error;
  _EntryStatus status;

  _BulkEntry(this.fileName, {this.activity, this.error, required this.status});
}

/// Imports several FIT files at once. Files whose activity already exists (same activity type and start time,
/// see [Sessions.activityExistsAt]) or that appear twice in the selection are
/// skipped. Activities are saved with their default type and no exertion.
class BulkImportScreen extends StatefulWidget {
  final List<PickedFileData> files;

  const BulkImportScreen(this.files, {super.key});

  @override
  State<BulkImportScreen> createState() => _BulkImportScreenState();
}

class _BulkImportScreenState extends State<BulkImportScreen> {
  final List<_BulkEntry> _entries = [];
  bool _importing = false;
  int _importedCount = 0;

  Iterable<_BulkEntry> _withStatus(_EntryStatus status) =>
      _entries.where((e) => e.status == status);

  @override
  void initState() {
    super.initState();
    _addFiles(widget.files);
  }

  void _addFiles(List<PickedFileData> files) {
    final sessions = context.read<Sessions>();
    final seen = <String>{};

    for (final file in files) {
      ImportedActivity activity;
      try {
        activity = parseFit(file.bytes);
      } on FitParseException catch (e) {
        _entries.add(_BulkEntry(file.name,
            error: e.message, status: _EntryStatus.error));
        continue;
      } catch (e) {
        _entries.add(_BulkEntry(file.name,
            error: 'Could not read FIT file.', status: _EntryStatus.error));
        continue;
      }

      final isDuplicate = !seen.add(_key(activity)) ||
          sessions.activityExistsAt(
              activity.defaultActivityType, activity.startTime);
      _entries.add(_BulkEntry(file.name,
          activity: activity,
          status: isDuplicate ? _EntryStatus.duplicate : _EntryStatus.ready));
    }
    _entries.sort((a, b) {
      if (a.activity == null || b.activity == null) {
        return a.activity == null ? 1 : -1;
      }
      return a.activity!.startTime.compareTo(b.activity!.startTime);
    });
  }

  /// Identifies an activity within the selection, matching the precision of
  /// [Sessions.activityExistsAt].
  String _key(ImportedActivity a) {
    final t = a.startTime.toLocal();
    return '${a.defaultActivityType.toLowerCase()}|'
        '${DateTime(t.year, t.month, t.day, t.hour, t.minute)}';
  }

  Future<void> _import() async {
    final sessions = context.read<Sessions>();
    setState(() {
      _importing = true;
      _importedCount = 0;
    });

    for (final entry in _withStatus(_EntryStatus.ready).toList()) {
      final a = entry.activity!;
      final session = a.toSession(activityType: a.defaultActivityType);
      final location = Location("");
      if (a.hasStartPosition) {
        final position = MapPosition(a.startLat!, a.startLng!);
        location.mapPosition = position;
        final place = await getPlacemarkFromOpenStreetMap(position);
        if (place != null) location.setFromPlaces(place);
        // Nominatim allows at most one request per second.
        await Future.delayed(const Duration(seconds: 1));
      }
      if (!mounted) return;
      session.location = location;
      sessions.addSessionFB(session);
      setState(() {
        entry.status = _EntryStatus.imported;
        _importedCount++;
      });
    }

    setState(() => _importing = false);
    _showMessage('Imported $_importedCount activities.');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatDate(DateTime d) {
    final t = d.toLocal();
    return "${t.year}-${t.month.toString().padLeft(2, '0')}-"
        "${t.day.toString().padLeft(2, '0')}  "
        "${t.hour.toString().padLeft(2, '0')}:"
        "${t.minute.toString().padLeft(2, '0')}";
  }

  Widget _entryTile(_BulkEntry entry, ColorScheme colors) {
    final a = entry.activity;
    final (IconData icon, Color color, String label) = switch (entry.status) {
      _EntryStatus.ready => (Icons.add_circle_outline, colors.primary, "New"),
      _EntryStatus.duplicate => (
          Icons.content_copy,
          colors.onSurfaceVariant,
          "Already imported"
        ),
      _EntryStatus.error => (Icons.error_outline, colors.error, "Error"),
      _EntryStatus.imported => (Icons.check_circle, colors.primary, "Imported"),
    };

    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(a != null
          ? a.hasDistance
              ? "${a.defaultActivityType} · ${a.distanceKm.toStringAsFixed(2)} km"
              : a.defaultActivityType
          : entry.fileName),
      subtitle: Text(a != null
          ? "${_formatDate(a.startTime)}\n${entry.fileName}"
          : entry.error ?? ""),
      isThreeLine: a != null,
      trailing: Text(label, style: TextStyle(color: color)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final readyCount = _withStatus(_EntryStatus.ready).length;
    final duplicateCount = _withStatus(_EntryStatus.duplicate).length;
    final errorCount = _withStatus(_EntryStatus.error).length;

    return Scaffold(
      appBar: AppBar(title: const Text("Bulk import")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              "$readyCount new · $duplicateCount already imported"
              "${errorCount > 0 ? " · $errorCount unreadable" : ""}",
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ),
          if (_importing) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              children: [
                for (final entry in _entries) _entryTile(entry, colors)
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _importing || readyCount == 0 ? null : _import,
                  icon: const Icon(Icons.save),
                  label: Text(_importing
                      ? "Importing $_importedCount of ${_importedCount + readyCount}…"
                      : "Import $readyCount activities"),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
