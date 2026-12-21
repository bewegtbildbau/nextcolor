import 'package:flutter_test/flutter_test.dart';
import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/data/local_backend.dart';
import 'package:nextcolor/models/core_session.dart';

/// A collection backed by an in-memory "file" (an encoded string), so the
/// tests exercise the same encode/decode path as the real files.
class _FakeFile {
  String? contents;
  int saves = 0;

  Future<Map<String, Map<String, dynamic>>> load() async {
    if (contents == null) return {};
    final decoded = decodeDocs(contents!) as Map;
    return {
      for (final e in decoded.entries)
        e.key as String: Map<String, dynamic>.from(e.value as Map)
    };
  }

  Future<void> save(Map<String, Map<String, dynamic>> docs) async {
    saves++;
    contents = encodeDocs(docs);
  }
}

LocalDocCollection _collection(_FakeFile file, {bool readOnly = false}) =>
    LocalDocCollection('users/local/sessions', LocalBackend(),
        loader: file.load, saver: readOnly ? null : file.save,
        readOnly: readOnly);

void main() {
  test('set, get and delete', () async {
    final file = _FakeFile();
    final c = _collection(file);

    final id = c.newId();
    expect(id.length, 20);

    await c.set(id, {'Name': 'a', 'Count': 1});
    expect((await c.get(id))!.data, {'Name': 'a', 'Count': 1});

    await c.update(id, {'Count': 2});
    expect((await c.get(id))!.data, {'Name': 'a', 'Count': 2});

    await c.delete(id);
    expect(await c.get(id), isNull);
  });

  test('a burst of writes is saved completely, in a few saves', () async {
    final file = _FakeFile();
    final c = _collection(file);

    // Not awaited one by one, like an import.
    await Future.wait([
      for (var i = 0; i < 1000; i++) c.add({'Name': 'session $i'})
    ]);
    await c.set('last', {'Name': 'last'});
    await c.flush();

    expect(file.saves, lessThan(10));
    final reloaded = await _collection(file).getAll();
    expect(reloaded.length, 1001);
    expect(reloaded.any((d) => d.id == 'last'), isTrue);
  });

  test('setAll writes many docs as one change event', () async {
    final file = _FakeFile();
    final c = _collection(file);
    await c.set('a', {'Name': 'old'});

    final events = <List<DocChange>>[];
    final sub = c.watch().listen(events.add);
    await Future<void>.delayed(Duration.zero); // initial event

    await c.setAll({
      'a': {'Name': 'new'},
      for (var i = 0; i < 300; i++) 'n$i': {'Name': 'session $i'},
    });
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    await c.flush();

    expect(events.length, 2); // initial + one for the whole batch
    expect(events[1].length, 301);
    expect(events[1].first.type, DocChangeType.modified);
    expect(events[1].last.type, DocChangeType.added);
    final reloaded = await _collection(file).getAll();
    expect(reloaded.length, 301);
    expect((await _collection(file).get('a'))!.data['Name'], 'new');
  });

  test('deleteAll removes many docs as one change event', () async {
    final file = _FakeFile();
    final c = _collection(file);
    await c.setAll({for (var i = 0; i < 5; i++) 'd$i': {'Name': 'doc $i'}});

    final events = <List<DocChange>>[];
    final sub = c.watch().listen(events.add);
    await Future<void>.delayed(Duration.zero); // initial event

    await c.deleteAll(['d0', 'd1', 'd2', 'missing']);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    await c.flush();

    expect(events.length, 2); // initial + one for the whole batch
    expect(events[1].length, 3);
    expect(events[1].every((ch) => ch.type == DocChangeType.removed), isTrue);
    final reloaded = await _collection(file).getAll();
    expect(reloaded.map((d) => d.id).toSet(), {'d3', 'd4'});
  });

  test('changes are written and survive a reload, with dates', () async {
    final file = _FakeFile();
    final c = _collection(file);
    final date = DateTime(2025, 3, 4, 5, 6, 7);

    await c.set('x', {'LastModified': date, 'List': [date]});
    await c.flush();

    final reloaded = _collection(file);
    final doc = await reloaded.get('x');
    expect(doc!.data['LastModified'], date);
    expect(doc.data['List'], [date]);
  });

  test('returned data is a copy', () async {
    final c = _collection(_FakeFile());
    await c.set('x', {'Nested': {'a': 1}});

    final doc = await c.get('x');
    (doc!.data['Nested'] as Map)['a'] = 2;

    expect(((await c.get('x'))!.data['Nested'] as Map)['a'], 1);
  });

  test('watch emits existing docs first, then changes', () async {
    final c = _collection(_FakeFile());
    await c.set('old', {'n': 1});

    final batches = <List<DocChange>>[];
    final sub = c.watch().listen(batches.add);
    await pumpEventQueue();

    await c.set('new', {'n': 2});
    await c.set('old', {'n': 3});
    await c.delete('new');
    await pumpEventQueue();
    await sub.cancel();

    expect(batches.map((b) => b.map((ch) => (ch.type, ch.doc.id)).toList()),
        [
          [(DocChangeType.added, 'old')],
          [(DocChangeType.added, 'new')],
          [(DocChangeType.modified, 'old')],
          [(DocChangeType.removed, 'new')],
        ]);
  });

  test('getAll orders and whereGreaterThan filters by date', () async {
    final c = _collection(_FakeFile());
    await c.set('a', {'t': DateTime(2020)});
    await c.set('b', {'t': DateTime(2022)});
    await c.set('c', {'t': DateTime(2021)});

    final ordered = await c.getAll(orderBy: 't', descending: true);
    expect(ordered.map((d) => d.id), ['b', 'c', 'a']);

    final newer = await c.whereGreaterThan('t', DateTime(2020, 6));
    expect(newer.map((d) => d.id).toSet(), {'b', 'c'});
  });

  test('read-only collections reject writes', () async {
    final c = _collection(_FakeFile(), readOnly: true);
    expect(() => c.set('x', {}), throwsUnsupportedError);
    expect(() => c.delete('x'), throwsUnsupportedError);
  });

  test('a session survives a round trip through the store', () async {
    final c = _collection(_FakeFile());
    final session = Session()
      ..date = DateTime(2025, 1, 2, 18, 30)
      ..notes = 'good day'
      ..exertionLevel = 7;

    await c.set('s1', session.toJsonFB(updateTimeStamp: true));
    final doc = await c.get('s1');
    final loaded = Session.fromJsonFB(doc!.data, importID: doc.id);

    expect(loaded.id, 's1');
    expect(loaded.date, session.date);
    expect(loaded.notes, 'good day');
    expect(loaded.exertionLevel, 7);
    expect(loaded.lastModified.isAfter(DateTime(2025)), isTrue);
  });

  test('a session date saved in UTC is read as local time', () {
    final date = DateTime.utc(2026, 6, 14, 16);
    final json = (Session()..date = date).toJsonFB(updateTimeStamp: true);
    expect(Session.fromJsonFB(json).date, date.toLocal());
  });

  test('parseDateTime reads every stored format', () {
    final date = DateTime.utc(2024, 5, 6);
    expect(parseDateTime(date), date);
    expect(parseDateTime(date.toIso8601String()), date);
    expect(parseDateTime(date.millisecondsSinceEpoch).toUtc(), date);
    expect(parseDateTime(null), DateTime.fromMillisecondsSinceEpoch(0));
  });
}
