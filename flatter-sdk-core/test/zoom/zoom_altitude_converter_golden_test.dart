import 'dart:math' as math;
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shared_vectors.dart';

void main() {
  test('Zoom conversion matches the Kotlin golden data', () {
    const converters = {
      'googlemaps': WebMercatorZoomAltitudeConverter(),
      'longdo': WebMercatorZoomAltitudeConverter(),
      'maplibre': WebMercatorZoomAltitudeConverter(zoomOffset: 1),
      'mapbox': WebMercatorZoomAltitudeConverter(zoomOffset: 1),
      'maptiler': WebMercatorZoomAltitudeConverter(zoomOffset: 1),
      'tomtom': GroundScaleZoomAltitudeConverter(baseZoomOffset: 1.76),
    };
    final rows = fixture('zoom-golden').toList();
    expect(rows, hasLength(1920));
    for (final row in rows) {
      final converter = converters[row.first]!;
      final [zoom, latitude, tilt, altitude, roundTrip] =
          row.skip(1).map(double.parse).toList();
      expect(
        converter.zoomLevelToAltitude(
            zoomLevel: zoom, latitude: latitude, tilt: tilt),
        closeTo(altitude, math.max(1e-9, altitude * 1e-14)),
        reason: row.join('|'),
      );
      expect(
        converter.altitudeToZoomLevel(
            altitude: altitude, latitude: latitude, tilt: tilt),
        closeTo(roundTrip, 1e-12),
        reason: row.join('|'),
      );
    }
  });
}
