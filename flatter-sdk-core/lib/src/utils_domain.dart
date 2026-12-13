import 'dart:developer' as developer;
import 'features/geo_point.dart';

void printPoints(String tag, List<GeoPointInterface> points) {
  developer.log('-----------', name: tag);
  for (final point in points)
    developer.log(GeoPoint.from(point).toUrlValue(), name: tag);
}

int calculateZIndex(GeoPointInterface geoPointBase) =>
    (-geoPointBase.latitude * 1000000 - geoPointBase.longitude + .5)
        .clamp(-2147483648.0, 2147483647.0)
        .floor();
double normalizeLng(double lng) =>
    ((lng + 180).remainder(360) + 360) % 360 - 180;
