import 'dart:math' as math;
import '../features/geo_point.dart';
import 'projected_point.dart';
import 'projection_interface.dart';
import 'earth.dart';

const WEB_MERCATOR_MAX_EXTENT_METERS = math.pi * Earth.RADIUS_METERS;
const WEB_MERCATOR_MAX_LATITUDE = 85.05112878;
const WebMercator = WebMercatorProjection._();

class WebMercatorProjection implements ProjectionInterface {
  const WebMercatorProjection._();

  @override
  ProjectedPoint project(GeoPointInterface position) {
    final wrapped = position.wrap();
    final lat = math.min(math.max(wrapped.latitude, -WEB_MERCATOR_MAX_LATITUDE),
        WEB_MERCATOR_MAX_LATITUDE);
    return ProjectedPoint(
      wrapped.longitude * WEB_MERCATOR_MAX_EXTENT_METERS / 180,
      math.log(math.tan((90 + lat) * math.pi / 360)) *
          WEB_MERCATOR_MAX_EXTENT_METERS /
          math.pi,
    );
  }

  @override
  GeoPointInterface unproject(ProjectedPoint point) => GeoPoint.fromLatLong(
        (2 *
                    math.atan(math.exp(
                        point.y * math.pi / WEB_MERCATOR_MAX_EXTENT_METERS)) -
                math.pi / 2) *
            180 /
            math.pi,
        point.x * 180 / WEB_MERCATOR_MAX_EXTENT_METERS,
      ).wrap();
}
