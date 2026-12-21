import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:nextcolor/data/doc_store.dart';

/// [DataBackend] on Cloud Firestore. Converts Firestore [Timestamp]s to
/// [DateTime] on every read; Firestore stores written [DateTime]s as
/// timestamps by itself.
class FirestoreBackend implements DataBackend {
  final FirebaseFirestore _db;

  FirestoreBackend([FirebaseFirestore? db])
      : _db = db ?? FirebaseFirestore.instance;

  @override
  bool get isOnline => true;

  @override
  DocCollection collection(String path) =>
      FirestoreDocCollection(_db.collection(path));

  @override
  Future<void> clearCache() async {
    await _db.terminate();
    await _db.clearPersistence();
  }
}

class FirestoreDocCollection implements DocCollection {
  final CollectionReference<Map<String, dynamic>> ref;

  FirestoreDocCollection(this.ref);

  static GetOptions _options(ReadSource source) => switch (source) {
        ReadSource.any => const GetOptions(),
        ReadSource.cache => const GetOptions(source: Source.cache),
        ReadSource.server => const GetOptions(source: Source.server),
      };

  static Doc _doc(DocumentSnapshot<Map<String, dynamic>> snapshot) =>
      Doc(snapshot.id, _fromFirestore(snapshot.data() ?? {}));

  static Map<String, dynamic> _fromFirestore(Map<String, dynamic> data) =>
      _convert(data) as Map<String, dynamic>;

  static dynamic _convert(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is Map) {
      return <String, dynamic>{
        for (final e in value.entries) e.key.toString(): _convert(e.value)
      };
    }
    if (value is List) return value.map(_convert).toList();
    return value;
  }

  @override
  String newId() => ref.doc().id;

  @override
  Future<List<Doc>> getAll(
      {String? orderBy,
      bool descending = false,
      ReadSource source = ReadSource.any}) async {
    Query<Map<String, dynamic>> query = ref;
    if (orderBy != null) query = query.orderBy(orderBy, descending: descending);
    final snapshot = await query.get(_options(source));
    return snapshot.docs.map(_doc).toList();
  }

  @override
  Future<List<Doc>> whereGreaterThan(String field, Object value) async {
    final snapshot = await ref.where(field, isGreaterThan: value).get();
    return snapshot.docs.map(_doc).toList();
  }

  @override
  Future<List<Doc>> whereEquals(String field, Object? value) async {
    final snapshot = await ref.where(field, isEqualTo: value).get();
    return snapshot.docs.map(_doc).toList();
  }

  @override
  Future<Doc?> get(String id, {ReadSource source = ReadSource.any}) async {
    final snapshot = await ref.doc(id).get(_options(source));
    return snapshot.exists ? _doc(snapshot) : null;
  }

  @override
  Stream<List<DocChange>> watch(
      {String? orderBy, bool descending = false, int? limit}) {
    Query<Map<String, dynamic>> query = ref;
    if (orderBy != null) query = query.orderBy(orderBy, descending: descending);
    if (limit != null) query = query.limit(limit);
    return query.snapshots().map((snapshot) => snapshot.docChanges
        .map((change) => DocChange(
            switch (change.type) {
              DocumentChangeType.added => DocChangeType.added,
              DocumentChangeType.modified => DocChangeType.modified,
              DocumentChangeType.removed => DocChangeType.removed,
            },
            _doc(change.doc)))
        .toList());
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data, {bool merge = false}) =>
      ref.doc(id).set(data, SetOptions(merge: merge));

  /// Firestore allows at most 500 writes per batch.
  static const _batchLimit = 500;

  @override
  Future<void> setAll(Map<String, Map<String, dynamic>> docs) {
    final entries = docs.entries.toList();
    final commits = <Future<void>>[];
    for (var i = 0; i < entries.length; i += _batchLimit) {
      final batch = ref.firestore.batch();
      for (final e in entries.skip(i).take(_batchLimit)) {
        batch.set(ref.doc(e.key), e.value);
      }
      commits.add(batch.commit());
    }
    return Future.wait(commits);
  }

  @override
  Future<void> update(String id, Map<String, dynamic> data) =>
      ref.doc(id).update(data);

  @override
  Future<String> add(Map<String, dynamic> data) async =>
      (await ref.add(data)).id;

  @override
  Future<void> delete(String id) => ref.doc(id).delete();

  @override
  Future<void> deleteAll(Iterable<String> ids) {
    final all = ids.toList();
    final commits = <Future<void>>[];
    for (var i = 0; i < all.length; i += _batchLimit) {
      final batch = ref.firestore.batch();
      for (final id in all.skip(i).take(_batchLimit)) {
        batch.delete(ref.doc(id));
      }
      commits.add(batch.commit());
    }
    return Future.wait(commits);
  }

  @override
  DocCollection subcollection(String docId, String name) =>
      FirestoreDocCollection(ref.doc(docId).collection(name));
}
