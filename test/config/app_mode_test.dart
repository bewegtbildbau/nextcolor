import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextcolor/config/app_mode.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('app_mode_test');
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    directory.deleteSync(recursive: true);
  });

  test('crash reports are undecided until the user answers', () async {
    expect(await loadCrashReportsChoice(), isNull);
    await saveCrashReportsChoice(false);
    expect(await loadCrashReportsChoice(), isFalse);
    await saveCrashReportsChoice(true);
    expect(await loadCrashReportsChoice(), isTrue);
  });

  test('a mode file from an earlier version counts as undecided', () async {
    File('${directory.path}/app_mode.json')
        .writeAsStringSync('{"localOnly":true}');
    expect(await loadLocalOnlyChoice(), isTrue);
    expect(await loadCrashReportsChoice(), isNull);
  });

  test('saving one choice keeps the other', () async {
    await saveCrashReportsChoice(true);
    await saveLocalOnlyChoice(true);
    expect(await loadCrashReportsChoice(), isTrue);
    await saveCrashReportsChoice(false);
    expect(await loadLocalOnlyChoice(), isTrue);
  });
}
