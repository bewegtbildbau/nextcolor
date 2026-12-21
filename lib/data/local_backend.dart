import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:logger/logger.dart';
import 'package:path_provider/path_provider.dart';

import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/data/doc_store.dart';

final _logger = Logger();

/// Asset with the shared activities bundled with the app (see README).
const catalogActivitiesAsset = 'assets/catalog/public_activities.json';

/// Asset with the shared locations bundled with the app (see README).
const catalogLocationsAsset = 'assets/catalog/public_locations.json';

const _dateKey = r'$date';

/// JSON encoding that keeps [DateTime] values as `{"$date": "<ISO-8601>"}`.
String encodeDocs(Object? value, {bool pretty = false}) {
  Object? toEncodable(Object? v) =>
      v is DateTime ? {_dateKey: v.toIso8601String()} : v;
  return (pretty
          ? JsonEncoder.withIndent('  ', toEncodable)
          : JsonEncoder(toEncodable))
      .convert(value);
}

/// Inverse of [encodeDocs].
dynamic decodeDocs(String source) => jsonDecode(source, reviver: (key, value) {
      if (value is Map && value.length == 1 && value[_dateKey] is String) {
        return DateTime.tryParse(value[_dateKey] as String) ?? value;
      }
      return value;
    });

/// [DataBackend] that keeps everything on the device:
/// - the user document and the user's own collections (`users/...`) in JSON
///   files in the app's documents directory,
/// - the shared activities and locations read-only from the catalog assets,
/// - everything else (submissions, flags, notifications, events) only in
///   memory; local mode has no UI for them.
class LocalBackend implements DataBackend {
  final Map<String, LocalDocCollection> _collections = {};
  Directory? _directory;

  @override
  bool get isOnline => false;

  @override
  DocCollection collection(String path) =>
      _collections.putIfAbsent(path, () => _create(path));

  LocalDocCollection _create(String path) {
    if (path == firebasePublicActivities) {
      return LocalDocCollection(path, this,
          loader: () => _loadAsset(catalogActivitiesAsset), readOnly: true);
    }
    if (path == firebasePublicLocations) {
      return LocalDocCollection(path, this,
          loader: () => _loadAsset(catalogLocationsAsset), readOnly: true);
    }
    if (path == firebaseUsers || path.startsWith('$firebaseUsers/')) {
      return LocalDocCollection(path, this,
          loader: () => _loadFile(path), saver: (docs) => _saveFile(path, docs));
    }
    return LocalDocCollection(path, this, loader: () async => {});
  }

  Future<Directory> _dataDirectory() async {
    if (_directory != null) return _directory!;
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/local_data');
    await directory.create(recursive: true);
    return _directory = directory;
  }

  Future<File> _file(String path) async {
    final name = path.replaceAll('/', '__');
    return File('${(await _dataDirectory()).path}/$name.json');
  }

  Future<Map<String, Map<String, dynamic>>> _loadFile(String path) async {
    final file = await _file(path);
    if (!await file.exists()) return {};
    try {
      return _asDocs(decodeDocs(await file.readAsString()));
    } catch (e) {
      // Keep the unreadable file instead of overwriting it on the next save.
      final backup = File('${file.path}.corrupt');
      await file.rename(backup.path);
      _logger.e('Could not read ${file.path}, moved it to ${backup.path}: $e');
      return {};
    }
  }

  Future<void> _saveFile(
      String path, Map<String, Map<String, dynamic>> docs) async {
    final file = await _file(path);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(encodeDocs(docs), flush: true);
    await temp.rename(file.path);
  }

  Future<Map<String, Map<String, dynamic>>> _loadAsset(String asset) async {
    try {
      return _asDocs(decodeDocs(await rootBundle.loadString(asset)));
    } catch (e) {
      _logger.w('Catalog $asset not available: $e');
      return {};
    }
  }

  static Map<String, Map<String, dynamic>> _asDocs(dynamic decoded) {
    if (decoded is! Map) return {};
    return {
      for (final e in decoded.entries)
        if (e.value is Map)
          e.key.toString(): Map<String, dynamic>.from(e.value as Map)
    };
  }

  @override
  Future<void> clearCache() async {}
}

/// An in-memory collection that is loaded once by [loader] and, if [saver] is
/// given, written back after every change.
class LocalDocCollection implements DocCollection {
  final String path;
  final LocalBackend _backend;
  final Future<Map<String, Map<String, dynamic>>> Function() loader;
  final Future<void> Function(Map<String, Map<String, dynamic>> docs)? saver;
  final bool readOnly;

  Map<String, Map<String, dynamic>>? _docs;
  Future<void>? _loading;
  Future<void> _saving = Future.value();
  bool _saveQueued = false;
  final List<StreamController<List<DocChange>>> _watchers = [];

  LocalDocCollection(this.path, this._backend,
      {required this.loader, this.saver, this.readOnly = false});

  Future<Map<String, Map<String, dynamic>>> _load() async {
    await (_loading ??= loader().then((docs) => _docs = docs));
    return _docs!;
  }

  Doc _doc(String id, Map<String, dynamic> data) =>
      Doc(id, deepCopy(data) as Map<String, dynamic>);

  List<Doc> _sorted(Map<String, Map<String, dynamic>> docs,
      {String? orderBy, bool descending = false}) {
    final entries = docs.entries.toList();
    if (orderBy != null) {
      entries.sort((a, b) => descending
          ? compareField(b.value, a.value, orderBy)
          : compareField(a.value, b.value, orderBy));
    }
    return entries.map((e) => _doc(e.key, e.value)).toList();
  }

  void _checkWritable() {
    if (readOnly) {
      throw UnsupportedError('$path is read-only in local mode');
    }
  }

  void _changed(List<DocChange> changes) {
    for (final watcher in _watchers) {
      watcher.add(changes);
    }
    _scheduleSave();
  }

  /// Queues one save of the state at the time it runs. Changes made while a
  /// save is waiting are picked up by it, so a burst of writes (an import of
  /// a thousand sessions) costs a few saves instead of one per write.
  void _scheduleSave() {
    final save = saver;
    if (save == null || _saveQueued) return;
    _saveQueued = true;
    _saving = _saving.then((_) {
      _saveQueued = false;
      // A shallow copy is enough: set() always stores a new map and nothing
      // changes a stored map in place.
      return save(Map.of(_docs!));
    }).catchError((Object e) => _logger.e('Saving $path failed: $e'));
  }

  @override
  String newId() => generateDocId();

  @override
  Future<List<Doc>> getAll(
          {String? orderBy,
          bool descending = false,
          ReadSource source = ReadSource.any}) async =>
      _sorted(await _load(), orderBy: orderBy, descending: descending);

  @override
  Future<List<Doc>> whereGreaterThan(String field, Object value) async {
    final docs = await _load();
    return [
      for (final e in docs.entries)
        if (e.value[field] != null &&
            compareField(e.value, {field: value}, field) > 0)
          _doc(e.key, e.value)
    ];
  }

  @override
  Future<List<Doc>> whereEquals(String field, Object? value) async {
    final docs = await _load();
    return [
      for (final e in docs.entries)
        if (e.value[field] == value) _doc(e.key, e.value)
    ];
  }

  @override
  Future<Doc?> get(String id, {ReadSource source = ReadSource.any}) async {
    final data = (await _load())[id];
    return data == null ? null : _doc(id, data);
  }

  @override
  Stream<List<DocChange>> watch(
      {String? orderBy, bool descending = false, int? limit}) {
    late final StreamController<List<DocChange>> controller;
    controller = StreamController<List<DocChange>>(
      onListen: () async {
        final docs = await _load();
        if (controller.isClosed) return;
        var initial = _sorted(docs, orderBy: orderBy, descending: descending);
        if (limit != null && initial.length > limit) {
          initial = initial.sublist(0, limit);
        }
        controller
            .add(initial.map((d) => DocChange(DocChangeType.added, d)).toList());
        _watchers.add(controller);
      },
      onCancel: () {
        _watchers.remove(controller);
        controller.close();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data,
      {bool merge = false}) async {
    _checkWritable();
    final docs = await _load();
    final existing = docs[id];
    final value = deepCopy(data) as Map<String, dynamic>;
    docs[id] = merge && existing != null ? {...existing, ...value} : value;
    _changed([
      DocChange(existing == null ? DocChangeType.added : DocChangeType.modified,
          _doc(id, docs[id]!))
    ]);
  }

  @override
  Future<void> setAll(Map<String, Map<String, dynamic>> docs) async {
    _checkWritable();
    final stored = await _load();
    final changes = <DocChange>[];
    for (final e in docs.entries) {
      final existed = stored.containsKey(e.key);
      stored[e.key] = deepCopy(e.value) as Map<String, dynamic>;
      changes.add(DocChange(
          existed ? DocChangeType.modified : DocChangeType.added,
          _doc(e.key, stored[e.key]!)));
    }
    if (changes.isNotEmpty) _changed(changes);
  }

  @override
  Future<void> update(String id, Map<String, dynamic> data) async {
    final docs = await _load();
    if (!docs.containsKey(id)) {
      throw StateError('$path/$id does not exist');
    }
    await set(id, data, merge: true);
  }

  @override
  Future<String> add(Map<String, dynamic> data) async {
    final id = newId();
    await set(id, data);
    return id;
  }

  @override
  Future<void> delete(String id) async {
    _checkWritable();
    final docs = await _load();
    final removed = docs.remove(id);
    if (removed != null) {
      _changed([DocChange(DocChangeType.removed, _doc(id, removed))]);
    }
  }

  @override
  Future<void> deleteAll(Iterable<String> ids) async {
    _checkWritable();
    final docs = await _load();
    final changes = <DocChange>[];
    for (final id in ids) {
      final removed = docs.remove(id);
      if (removed != null) {
        changes.add(DocChange(DocChangeType.removed, _doc(id, removed)));
      }
    }
    if (changes.isNotEmpty) _changed(changes);
  }

  @override
  DocCollection subcollection(String docId, String name) =>
      _backend.collection('$path/$docId/$name');

  /// Completes once every change made so far is written to disk.
  Future<void> flush() => _saving;
}
