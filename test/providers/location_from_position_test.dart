import 'package:flutter_test/flutter_test.dart';
import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/data/local_backend.dart';
import 'package:nextcolor/models/core_mapposition.dart';
import 'package:nextcolor/providers/provider_locations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Two gyms less than 1 km apart, plus one without a position.
  const north = (52.5488, 13.3815);
  const south = (52.5411, 13.3869);
  late LocationPresets presets;

  setUpAll(() => backend = LocalBackend());

  setUp(() async {
    final public = LocalDocCollection('public', LocalBackend(),
        loader: () async => {
              // Sorted by name, so "A south" comes first in the list.
              'a': {
                'Name': 'A south',
                'Latitude': south.$1,
                'Longitude': south.$2,
              },
              'b': {
                'Name': 'B north',
                'Latitude': north.$1,
                'Longitude': north.$2,
              },
              'c': {'Name': 'C nowhere'},
            });
    presets = LocationPresets()
      ..publicLocationsCollection = public
      ..userLocationsCollection =
          LocalDocCollection('user', LocalBackend(), loader: () async => {});
    await presets.getLocationsFB();
  });

  String nameAt(double latitude, double longitude) =>
      presets.getLocationFromPosition(MapPosition(latitude, longitude)).name;

  test('picks the nearest location, not the first in the list', () {
    expect(nameAt(north.$1, north.$2), 'B north');
    expect(nameAt(south.$1, south.$2), 'A south');
  });

  test('finds a location within 2 km, but not further away', () {
    expect(nameAt(north.$1 + 0.015, north.$2), 'B north'); // about 1.7 km
    expect(nameAt(north.$1 + 0.020, north.$2), ''); // about 2.2 km
  });

  test('finds nothing without a position', () {
    expect(presets.getLocationFromPosition(null).name, '');
    expect(nameAt(0, 0), '');
  });
}
