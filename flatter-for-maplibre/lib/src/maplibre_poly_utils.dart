part of 'maplibre_shape_overlay_renderer.dart';

MapLibreFeature mapLibreFeature(
  String id,
  String type,
  Object coordinates,
  Map<String, Object> properties,
) => {
  'type': 'Feature',
  'id': id,
  'geometry': {'type': type, 'coordinates': coordinates},
  'properties': properties,
};

MapLibreFeature mapLibreFeatures(Iterable<MapLibreFeature> features) => {
  'type': 'FeatureCollection',
  'features': features.toList(),
};

extension MapLibreColorString on Color {
  String toMapLibreColorString() {
    final red = (r * 255).toInt();
    final green = (g * 255).toInt();
    final blue = (b * 255).toInt();
    return 'rgba($red, $green, $blue, $a)';
  }
}

List<double> coordinatesOf(GeoPointInterface point) => [
  point.longitude,
  point.latitude,
];

/// android-sdk の `createMapLibreLines` と同じ。unwrap 座標の単一パス。
List<MapLibreFeature> createMapLibreLines({
  required String id,
  required List<GeoPointInterface> points,
  required bool geodesic,
  required Color strokeColor,
  required double strokeWidth,
  int zIndex = 0,
}) {
  final path = buildUnwrappedPolylinePath(points, geodesic: geodesic);
  if (path.length < 2) return [];
  final fid = 'polyline-$id-0';
  return [
    mapLibreFeature(fid, 'LineString', path.map(coordinatesOf).toList(), {
      MapLibrePolylineLayerProp.STROKE_COLOR: strokeColor
          .toMapLibreColorString(),
      MapLibrePolylineLayerProp.STROKE_WIDTH: strokeWidth,
      'zIndex': zIndex,
      'id': fid,
    }),
  ];
}

/// android-sdk の `createMapLibrePolygons` と同じ。unwrap 座標の外周 1 リング + 全穴。
List<MapLibreFeature> createMapLibrePolygons({
  required String id,
  required List<GeoPointInterface> points,
  List<List<GeoPointInterface>> holes = const [],
  required bool geodesic,
  required Color fillColor,
  required int zIndex,
}) {
  final rings = buildUnwrappedPolygonRings(points, holes, geodesic: geodesic);
  if (rings.outerRings.isEmpty) return [];
  final holeRings = [
    for (final hole in rings.holeRings)
      if (_closedRing(hole) case final closed when closed.length >= 4) closed,
  ];
  final fid = 'polygon-$id-0';
  return [
    mapLibreFeature(
      fid,
      'Polygon',
      [_closedRing(rings.outerRings.first), ...holeRings],
      {
        MapLibrePolygonLayerProp.FILL_COLOR: fillColor.toMapLibreColorString(),
        'zIndex': zIndex,
        'id': fid,
      },
    ),
  ];
}

List<List<double>> _closedRing(List<GeoPointInterface> points) {
  final rings = points.map(coordinatesOf).toList();
  if (rings.isNotEmpty &&
      (rings.first[0] != rings.last[0] || rings.first[1] != rings.last[1])) {
    rings.add(rings.first);
  }
  return rings;
}
