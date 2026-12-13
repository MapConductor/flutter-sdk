import 'dart:convert';
import '../features/geo_point.dart';
import 'overlay_geometry.dart';

abstract final class OverlayGeoJson {
  static List<List<double>> _coordinates(List<GeoPointInterface> points) => [
        for (final p in points) [p.longitude, p.latitude]
      ];
  static String _feature(String type, Object coordinates) => jsonEncode({
        'type': 'Feature',
        'geometry': {'type': type, 'coordinates': coordinates},
        'properties': {}
      });
  static String? multiLineStringFeature(
          List<List<GeoPointInterface>> segments) =>
      segments.isEmpty
          ? null
          : _feature('MultiLineString', segments.map(_coordinates).toList());
  static String? polygonFeature(PolygonRings rings) {
    if (rings.outerRings.isEmpty) return null;
    if (rings.outerRings.length == 1)
      return _feature('Polygon', [
        for (final ring in [...rings.outerRings, ...rings.holeRings])
          _coordinates(closeRing(ring))
      ]);
    return _feature('MultiPolygon', [
      for (final ring in rings.outerRings) [_coordinates(closeRing(ring))]
    ]);
  }

  static String? ringsFeature(List<List<GeoPointInterface>> rings) =>
      polygonFeature(PolygonRings(outerRings: rings, holeRings: []));
}
