import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextcolor/utils/helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Location is allowed; [accuracy] is 0 for approximate, 1 for precise.
  List<String> mockLocation({required int accuracy}) {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'isLocationServiceEnabled' => true,
        'checkPermission' => 2, // while in use
        'getLocationAccuracy' => accuracy,
        'getCurrentPosition' => {
            'latitude': 52.5,
            'longitude': 13.4,
            'timestamp': DateTime.now().millisecondsSinceEpoch,
          },
        _ => null,
      };
    });
    return calls;
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('returns the position when precise location is allowed', () async {
    mockLocation(accuracy: 1);
    final position = await getPosition();
    expect(position.latitude, 52.5);
    expect(position.longitude, 13.4);
  });

  test('does not use approximate location', () async {
    final calls = mockLocation(accuracy: 0);
    await expectLater(getPosition(), throwsA(contains('approximate')));
    expect(calls, isNot(contains('getCurrentPosition')));
    expect(calls, isNot(contains('getLastKnownPosition')));
  });
}
