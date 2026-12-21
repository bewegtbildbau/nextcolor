/// A small document-store abstraction shaped after how the app has always
/// used Firestore: collections of JSON-like documents addressed by id, with a
/// change stream. [FirestoreBackend] wraps Firestore, [LocalBackend] keeps the
/// data in JSON files on the device.
///
/// Document data never contains backend-specific types: timestamps are plain
/// [DateTime] values (the Firestore backend converts at the boundary).
library;

import 'dart:math';

enum DocChangeType { added, modified, removed }

/// Where a read may be served from. Only meaningful for Firestore; the local
/// backend always reads from disk.
enum ReadSource { any, cache, server }

class Doc {
  final String id;
  final Map<String, dynamic> data;

  const Doc(this.id, this.data);
}

class DocChange {
  final DocChangeType type;
  final Doc doc;

  const DocChange(this.type, this.doc);
}

abstract class DocCollection {
  /// A fresh document id that can be used with [set].
  String newId();

  /// All documents, optionally ordered by [orderBy].
  Future<List<Doc>> getAll(
      {String? orderBy,
      bool descending = false,
      ReadSource source = ReadSource.any});

  /// Documents whose [field] is greater than [value].
  Future<List<Doc>> whereGreaterThan(String field, Object value);

  /// Documents whose [field] equals [value].
  Future<List<Doc>> whereEquals(String field, Object? value);

  /// A single document, or null if it does not exist.
  Future<Doc?> get(String id, {ReadSource source = ReadSource.any});

  /// Emits the current documents as [DocChangeType.added] changes first and
  /// then every later change, like a Firestore snapshot listener.
  Stream<List<DocChange>> watch(
      {String? orderBy, bool descending = false, int? limit});

  Future<void> set(String id, Map<String, dynamic> data, {bool merge = false});

  /// Writes several documents at once, like a Firestore batch: watchers get
  /// a few large change events instead of one per document, which keeps big
  /// imports from re-sorting and redrawing the list a thousand times.
  Future<void> setAll(Map<String, Map<String, dynamic>> docs);

  /// Merges [data] into an existing document.
  Future<void> update(String id, Map<String, dynamic> data);

  /// Adds a document under a new id and returns that id.
  Future<String> add(Map<String, dynamic> data);

  Future<void> delete(String id);

  /// Deletes several documents at once, like a Firestore batch.
  Future<void> deleteAll(Iterable<String> ids);

  /// The collection [name] nested under the document [docId].
  DocCollection subcollection(String docId, String name);
}

abstract class DataBackend {
  /// True when the app talks to a server with accounts and shared data
  /// (submissions, flags, notifications, admin tools).
  bool get isOnline;

  /// The collection at [path], e.g. `activities` or `users/<uid>/sessions`.
  DocCollection collection(String path);

  /// Discards locally cached data, e.g. after logging out.
  Future<void> clearCache();
}

/// The backend the app runs on. Set before the providers are created: in
/// `main()`, and again when the user switches modes (see `app_mode.dart`).
late DataBackend backend;

final Random _random = Random.secure();
const String _idChars =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

/// A random 20-character id in the same format as Firestore's.
String generateDocId() =>
    List.generate(20, (_) => _idChars[_random.nextInt(_idChars.length)])
        .join();

/// Deep copy of JSON-like data ([Map], [List], scalars and [DateTime]).
dynamic deepCopy(dynamic value) {
  if (value is Map) {
    return <String, dynamic>{
      for (final e in value.entries) e.key.toString(): deepCopy(e.value)
    };
  }
  if (value is List) return value.map(deepCopy).toList();
  return value;
}

/// Reads a timestamp stored by any backend or older file export: a [DateTime],
/// an ISO-8601 string, or milliseconds since epoch. Returns [fallback] for
/// anything else.
DateTime parseDateTime(dynamic value, {DateTime? fallback}) {
  if (value is DateTime) return value;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return fallback ?? DateTime.fromMillisecondsSinceEpoch(0);
}

int compareField(Map<String, dynamic> a, Map<String, dynamic> b, String field) {
  final x = a[field];
  final y = b[field];
  if (x == null && y == null) return 0;
  if (x == null) return -1;
  if (y == null) return 1;
  if (x is Comparable && y.runtimeType == x.runtimeType) {
    return x.compareTo(y);
  }
  return x.toString().compareTo(y.toString());
}
