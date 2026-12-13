import '../features/geo_point.dart';
import '../projection/map_coordinate_system.dart';
import '../projection/projected_point.dart';
import '../projection/web_mercator.dart';
import 'dart:ui' show Offset, Size;

abstract class MapViewHolderInterface<ActualMapView, ActualMap> {
  ActualMapView get mapView;
  ActualMap get map;

  Offset? toScreenOffset(GeoPointInterface position);

  Future<GeoPoint?> fromScreenOffset(Offset offset) async =>
      fromScreenOffsetSync(offset);

  GeoPoint? fromScreenOffsetSync(Offset offset) => null;

  MapCoordinateSystem get coordinateSystem => MapCoordinateSystem.WebMercator;

  ProjectedPoint? toProjectedPoint(GeoPointInterface position) =>
      WebMercator.project(position);

  GeoPoint? fromProjectedPoint(ProjectedPoint point) =>
      GeoPoint.from(WebMercator.unproject(point));

  /// Drivers provide the measured dimensions when their view is ready.
  Size? viewportSizePx() => null;
}
