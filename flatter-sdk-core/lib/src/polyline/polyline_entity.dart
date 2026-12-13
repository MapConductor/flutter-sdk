import '../overlay_value_hash.dart';
import '../features/geo_rect_bounds.dart';
import '../spherical/spherical.dart';
import 'polyline.dart';

abstract interface class PolylineEntityInterface<ActualPolyline> {
  ActualPolyline? get polyline;
  PolylineState get state;
  PolylineFingerPrint get fingerPrint;
  GeoRectBounds get bounds;
}

class PolylineEntity<ActualPolyline>
    implements PolylineEntityInterface<ActualPolyline> {
  PolylineEntity({required this.polyline, required this.state})
      : fingerPrint = state.fingerPrint();

  @override
  final ActualPolyline? polyline;
  @override
  final PolylineState state;
  @override
  final PolylineFingerPrint fingerPrint;

  GeoRectBounds? _bounds;
  Object? _boundsPoints;
  bool? _boundsGeodesic;

  @override
  GeoRectBounds get bounds {
    final points = state.points;
    final geodesic = state.geodesic;
    if (identical(points, _boundsPoints) && geodesic == _boundsGeodesic)
      return _bounds!;
    final next = GeoRectBounds();
    if (points.isNotEmpty) {
      if (geodesic) {
        next.extend(points.first);
        for (var i = 1; i < points.length; i++) {
          for (var sample = 1; sample <= 32; sample++) {
            next.extend(Spherical.interpolate(
                from: points[i - 1], to: points[i], fraction: sample / 32));
          }
        }
      } else {
        points.forEach(next.extend);
      }
    }
    _boundsPoints = points;
    _boundsGeodesic = geodesic;
    return _bounds = next;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PolylineEntity &&
          polyline == other.polyline &&
          state == other.state;
  @override
  int get hashCode =>
      signedInt32(31 * overlayValueHash(polyline) + state.hashCode);
}
