enum ProjectedUnit { Meters, Degrees, Other }

class MapCoordinateSystem {
  const MapCoordinateSystem({required this.code, required this.unit});

  final String? code;
  final ProjectedUnit unit;

  static const WebMercator =
      MapCoordinateSystem(code: 'EPSG:3857', unit: ProjectedUnit.Meters);
  static const WGS84 =
      MapCoordinateSystem(code: 'EPSG:4326', unit: ProjectedUnit.Degrees);
}
