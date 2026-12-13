import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';

GeoRectBounds expandBounds(GeoRectBounds bounds, double margin) {
  final span = bounds.toSpan();
  final center = bounds.center;
  if (span == null || center == null) return bounds;
  final latMargin = span.latitude * margin / 2;
  final lngMargin = span.longitude * margin / 2;
  return GeoRectBounds()
    ..extend(GeoPoint(
      latitude: center.latitude - span.latitude / 2 - latMargin,
      longitude: center.longitude - span.longitude / 2 - lngMargin,
    ))
    ..extend(GeoPoint(
      latitude: center.latitude + span.latitude / 2 + latMargin,
      longitude: center.longitude + span.longitude / 2 + lngMargin,
    ));
}
