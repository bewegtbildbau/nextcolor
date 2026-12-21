import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapPosition {
  double latitude = 0;
  double longitude = 0;

  MapPosition(this.latitude, this.longitude);

  bool get isEmpty => (latitude == 0 && longitude == 0);

  bool get isNotEmpty => !(latitude == 0 && longitude == 0);

  get toLatLng => LatLng(latitude, longitude);

  /// Distance to [other] in meters (haversine).
  double distanceTo(MapPosition other) {
    const earthRadius = 6378137.0;
    double toRadians(double degree) => degree * math.pi / 180;
    final dLat = toRadians(other.latitude - latitude);
    final dLon = toRadians(other.longitude - longitude);

    final a = math.pow(math.sin(dLat / 2), 2) +
        math.pow(math.sin(dLon / 2), 2) *
            math.cos(toRadians(latitude)) *
            math.cos(toRadians(other.latitude));
    return earthRadius * 2 * math.asin(math.sqrt(a));
  }

  MapPosition copyWith({double? latitude, double? longitude}) {
    return MapPosition(latitude ?? this.latitude, longitude ?? this.longitude);
  }
}
