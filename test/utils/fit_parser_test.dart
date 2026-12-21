import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextcolor/utils/fit_parser.dart';

// Base types.
const _enum = 0x00, _uint8 = 0x02, _uint16 = 0x84, _sint32 = 0x85;
const _uint32 = 0x86;

typedef _Field = (int number, int baseType, int value);

int _size(int baseType) => switch (baseType) {
      _enum || _uint8 => 1,
      _uint16 => 2,
      _ => 4,
    };

List<int> _int(int value, int size, Endian endian) {
  final bytes = [for (var i = 0; i < size; i++) (value >> (8 * i)) & 0xFF];
  return endian == Endian.little ? bytes : bytes.reversed.toList();
}

List<int> _definition(int message, List<_Field> fields,
        {int local = 0,
        Endian endian = Endian.little,
        List<int> developerSizes = const []}) =>
    [
      0x40 | (developerSizes.isEmpty ? 0 : 0x20) | local,
      0,
      endian == Endian.little ? 0 : 1,
      ..._int(message, 2, endian),
      fields.length,
      for (final (number, type, _) in fields) ...[number, _size(type), type],
      if (developerSizes.isNotEmpty) developerSizes.length,
      for (final size in developerSizes) ...[0, size, 0],
    ];

List<int> _data(List<_Field> fields,
        {int header = 0, Endian endian = Endian.little}) =>
    [
      header,
      for (final (_, type, value) in fields)
        ..._int(value, _size(type), endian),
    ];

Uint8List _file(List<int> records, {int headerSize = 14}) =>
    Uint8List.fromList([
      headerSize, 0x20, 0, 0,
      ..._int(records.length, 4, Endian.little),
      ...'.FIT'.codeUnits,
      if (headerSize == 14) ...[0, 0],
      ...records,
      0, 0, // checksum, not verified
    ]);

// 2026-06-14T16:00:00Z in seconds since the FIT epoch.
final _start =
    DateTime.utc(2026, 6, 14, 16).millisecondsSinceEpoch ~/ 1000 - 631065600;

/// A run: 10 km in 50 min, starting at 45° N, 90° W.
List<_Field> _run() => [
      (2, _uint32, _start),
      (3, _sint32, 1 << 29),
      (4, _sint32, -(1 << 30)),
      (5, _enum, 1),
      (7, _uint32, 3100000),
      (8, _uint32, 3000000),
      (9, _uint32, 1000000),
      (16, _uint8, 150),
      (17, _uint8, 175),
      (22, _uint16, 300),
    ];

List<_Field> _runWith(int number, int value) => [
      for (final f in _run()) f.$1 == number ? (f.$1, f.$2, value) : f,
    ];

Uint8List _session(List<_Field> fields) =>
    _file([..._definition(18, fields), ..._data(fields)]);

Matcher _throwsFit(String message) => throwsA(isA<FitParseException>()
    .having((e) => e.message, 'message', contains(message)));

void _expectRun(Uint8List bytes) {
  final a = parseFit(bytes);
  expect(a.sport, 'running');
  // Local time, as the import screen shows it without converting.
  expect(a.startTime, DateTime.utc(2026, 6, 14, 16).toLocal());
  expect(a.durationSeconds, 3000);
  expect(a.distanceMeters, 10000);
  expect(a.elevationGainMeters, 300);
  expect(a.avgHeartRate, 150);
  expect(a.maxHeartRate, 175);
  expect(a.startLat, 45);
  expect(a.startLng, -90);
}

void main() {
  test('reads all fields of a session', () => _expectRun(_session(_run())));

  test('reads a 12 byte header', () {
    _expectRun(
        _file([..._definition(18, _run()), ..._data(_run())], headerSize: 12));
  });

  test('reads big-endian messages', () {
    _expectRun(_file([
      ..._definition(18, _run(), endian: Endian.big),
      ..._data(_run(), endian: Endian.big),
    ]));
  });

  test('skips other messages, developer fields and compressed headers', () {
    final record = [(3, _uint8, 120), (5, _uint32, 42)];
    _expectRun(_file([
      ..._definition(20, record, local: 1, developerSizes: [2, 3]),
      ..._data(record, header: 1), 9, 9, 9, 9, 9,
      // Compressed timestamp header for local type 1.
      ..._data(record, header: 0x80 | (1 << 5) | 7), 9, 9, 9, 9, 9,
      // Local type 1 gets a new layout.
      ..._definition(18, _run(), local: 1),
      ..._data(_run(), header: 1),
    ]));
  });

  test('uses the first of several sessions', () {
    final second = _runWith(5, 2);
    _expectRun(_file([
      ..._definition(18, _run()),
      ..._data(_run()),
      ..._data(second),
    ]));
  });

  test('values marked as not set are left out', () {
    final a = parseFit(_session([
      (2, _uint32, _start),
      (3, _sint32, 0x7FFFFFFF),
      (4, _sint32, 0x7FFFFFFF),
      (5, _enum, 0xFF),
      (8, _uint32, 60000),
      (9, _uint32, 0xFFFFFFFF),
      (16, _uint8, 0xFF),
      (17, _uint8, 0xFF),
      (22, _uint16, 0xFFFF),
    ]));
    expect(a.sport, isNull);
    expect(a.distanceMeters, 0);
    expect(a.elevationGainMeters, isNull);
    expect(a.avgHeartRate, isNull);
    expect(a.maxHeartRate, isNull);
    expect(a.hasStartPosition, isFalse);
  });

  test('falls back to the elapsed time', () {
    expect(parseFit(_session(_runWith(8, 0xFFFFFFFF))).durationSeconds, 3100);
  });

  test('a sport missing from the list is called Other', () {
    expect(parseFit(_session(_runWith(5, 200))).defaultActivityType, 'Other');
  });

  test('sport names fit the rules in ImportedActivity', () {
    expect(parseFit(_session(_runWith(5, 31))).hasDistance, isFalse);
    expect(parseFit(_session(_runWith(5, 21))).usesSpeed, isTrue);
  });

  test('rejects a session without start time or duration', () {
    expect(() => parseFit(_session(_runWith(2, 0xFFFFFFFF))),
        _throwsFit('start time'));
    // Seconds since power-on instead of a date.
    expect(
        () => parseFit(_session(_runWith(2, 1000))), _throwsFit('start time'));
    final noDuration = _run()..removeWhere((f) => f.$1 == 7 || f.$1 == 8);
    expect(() => parseFit(_session(noDuration)), _throwsFit('duration'));
  });

  test('rejects files that are not FIT or have no session', () {
    expect(() => parseFit(Uint8List(0)), _throwsFit('not a FIT'));
    expect(() => parseFit(Uint8List(100)), _throwsFit('not a FIT'));
    expect(() => parseFit(_file([])), _throwsFit('No activity session'));
    expect(() => parseFit(_file([5, 1, 2])), _throwsFit('No activity session'));
  });

  test('a file cut off anywhere before the end of the session is rejected', () {
    final bytes = _session(_run());
    for (var length = 0; length < bytes.length - 2; length++) {
      expect(() => parseFit(Uint8List.sublistView(bytes, 0, length)),
          throwsA(isA<FitParseException>()),
          reason: 'cut to $length bytes');
    }
  });
}
