import 'dart:math' as math;

import '../features/geo_point.dart';
import '../projection/earth.dart';

double toRadians(double degrees) => degrees * math.pi / 180;
double toDegrees(double radians) => radians * 180 / math.pi;

const _radToDeg = 180.0 / math.pi;
const _degToRad = math.pi / 180.0;

double _interpolateAltitude(
    {required GeoPointInterface from,
    required GeoPointInterface to,
    required double fraction}) {
  if (from.altitude != null && to.altitude != null) {
    return from.altitude! + fraction * (to.altitude! - from.altitude!);
  }
  if (from.altitude != null) return from.altitude!;
  if (to.altitude != null) return to.altitude!;
  return 0.0;
}

abstract final class Spherical {
  static double computeDistanceBetween(
      GeoPointInterface from, GeoPointInterface to) {
    final lat1Rad = from.latitude * _degToRad;
    final lat2Rad = to.latitude * _degToRad;
    final deltaLat = (to.latitude - from.latitude) * _degToRad;
    final deltaLng = (to.longitude - from.longitude) * _degToRad;

    final haversineA = math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
        math.cos(lat1Rad) *
            math.cos(lat2Rad) *
            math.sin(deltaLng / 2) *
            math.sin(deltaLng / 2);

    final centralAngle =
        2 * math.atan2(math.sqrt(haversineA), math.sqrt(1 - haversineA));
    return Earth.RADIUS_METERS * centralAngle;
  }

  static double computeHeading(GeoPointInterface from, GeoPointInterface to) {
    final lat1Rad = from.latitude * _degToRad;
    final lat2Rad = to.latitude * _degToRad;
    final deltaLng = (to.longitude - from.longitude) * _degToRad;

    final deltaY = math.sin(deltaLng) * math.cos(lat2Rad);
    final deltaX = math.cos(lat1Rad) * math.sin(lat2Rad) -
        math.sin(lat1Rad) * math.cos(lat2Rad) * math.cos(deltaLng);

    var heading = math.atan2(deltaY, deltaX) * _radToDeg;
    while (heading > 180) heading -= 360;
    while (heading <= -180) heading += 360;

    return heading;
  }

  static GeoPoint computeOffset(
      {required GeoPointInterface origin,
      required double distance,
      required double heading}) {
    final distanceRad = distance / Earth.RADIUS_METERS;
    final headingRad = heading * _degToRad;
    final lat1Rad = origin.latitude * _degToRad;
    final lng1Rad = origin.longitude * _degToRad;

    final lat2Rad = math.asin(
      math.sin(lat1Rad) * math.cos(distanceRad) +
          math.cos(lat1Rad) * math.sin(distanceRad) * math.cos(headingRad),
    );

    final lng2Rad = lng1Rad +
        math.atan2(
          math.sin(headingRad) * math.sin(distanceRad) * math.cos(lat1Rad),
          math.cos(distanceRad) - math.sin(lat1Rad) * math.sin(lat2Rad),
        );

    return GeoPoint(
      latitude: lat2Rad * _radToDeg,
      longitude: lng2Rad * _radToDeg,
      altitude: origin.altitude ?? 0.0,
    );
  }

  static GeoPoint? computeOffsetOrigin(
      {required GeoPointInterface to,
      required double distance,
      required double heading}) {
    final reverseHeading = (heading + 180).remainder(360);

    try {
      return computeOffset(
          origin: to, distance: distance, heading: reverseHeading);
    } catch (_) {
      return null;
    }
  }

  static double computeLength(List<GeoPointInterface> path) {
    if (path.length < 2) return 0.0;

    var length = 0.0;
    for (var i = 1; i < path.length; i += 1) {
      length += computeDistanceBetween(path[i - 1], path[i]);
    }

    return length;
  }

  static double computeArea(List<GeoPointInterface> path) {
    return computeSignedArea(path).abs();
  }

/**
 * Signed area of a closed path in square meters.
 * Positive for a clockwise ring, negative for a counter-clockwise ring
 * (as seen on a north-up map, e.g. SW -> NW -> NE -> SE is clockwise and positive).
 */
  static double computeSignedArea(List<GeoPointInterface> path) {
    if (path.length < 3) return 0.0;

    var area = 0.0;
    final pointCount = path.length;

    for (var i = 0; i < path.length; i += 1) {
      final j = (i + 1) % pointCount;
      final lat1 = path[i].latitude * _degToRad;
      final lat2 = path[j].latitude * _degToRad;
      final deltaLng = (path[j].longitude - path[i].longitude) * _degToRad;

      area += deltaLng * (2 + math.sin(lat1) + math.sin(lat2));
    }

    return area * Earth.RADIUS_METERS * Earth.RADIUS_METERS / 2.0;
  }

  static GeoPoint interpolate(
      {required GeoPointInterface from,
      required GeoPointInterface to,
      required double fraction}) {
    final lat1 = toRadians(from.latitude);
    final lng1 = toRadians(from.longitude);
    final lat2 = toRadians(to.latitude);
    final lng2 = toRadians(to.longitude);

    final x1 = math.cos(lat1) * math.cos(lng1);
    final y1 = math.cos(lat1) * math.sin(lng1);
    final z1 = math.sin(lat1);

    final x2 = math.cos(lat2) * math.cos(lng2);
    final y2 = math.cos(lat2) * math.sin(lng2);
    final z2 = math.sin(lat2);

    final dot = x1 * x2 + y1 * y2 + z1 * z2;
    final angle = math.acos(math.max(-1.0, math.min(1.0, dot)));

    if (angle < 1e-6) {
      return GeoPoint(
        latitude: from.latitude + fraction * (to.latitude - from.latitude),
        longitude: from.longitude + fraction * (to.longitude - from.longitude),
        altitude: _interpolateAltitude(from: from, to: to, fraction: fraction),
      );
    }

    final sinAngle = math.sin(angle);
    final weightFrom = math.sin((1 - fraction) * angle) / sinAngle;
    final weightTo = math.sin(fraction * angle) / sinAngle;

    final vectorX = weightFrom * x1 + weightTo * x2;
    final vectorY = weightFrom * y1 + weightTo * y2;
    final vectorZ = weightFrom * z1 + weightTo * z2;

    return GeoPoint(
      latitude: toDegrees(math.asin(vectorZ)),
      longitude: toDegrees(math.atan2(vectorY, vectorX)),
      altitude: _interpolateAltitude(from: from, to: to, fraction: fraction),
    );
  }
}
