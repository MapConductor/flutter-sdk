import '../features/geo_point.dart';

GeoPoint createOppositeMeridianPoint(GeoPointInterface point) => GeoPoint(
      latitude: point.latitude,
      longitude: point.longitude >= 0 ? -180 : 180,
      altitude: point.altitude ?? 0,
    );
