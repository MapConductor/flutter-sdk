import 'create_interpolate_points.dart';
import 'point_on_geodesic_line_or_null.dart';
import 'dart:math' as math;

import '../features/geo_point.dart';
import '../projection/earth.dart';
import 'spherical.dart' show toRadians, toDegrees;

// Path operations that follow the geodesic curve, exposed as WGS84Geodesic.* .

const _flattening = Earth.FLATTENING;
const _semiMinorAxis = Earth.SEMI_MINOR_AXIS_METERS;

typedef _InverseResult = ({double distance, double initialBearingRad});

double _normalizeLng(double lng) {
  return ((((lng + 180.0) % 360.0) + 360.0) % 360.0) - 180.0;
}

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

_InverseResult _sphericalFallbackInverse(
    GeoPointInterface from, GeoPointInterface to) {
  final lat1 = toRadians(from.latitude);
  final lat2 = toRadians(to.latitude);
  final deltaLat = toRadians(to.latitude - from.latitude);
  final deltaLng = toRadians(to.longitude - from.longitude);
  final a = math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
      math.cos(lat1) *
          math.cos(lat2) *
          math.sin(deltaLng / 2) *
          math.sin(deltaLng / 2);
  final centralAngle = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  final y = math.sin(deltaLng) * math.cos(lat2);
  final x = math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(deltaLng);
  return (
    distance: Earth.RADIUS_METERS * centralAngle,
    initialBearingRad: math.atan2(y, x),
  );
}

_InverseResult _inverseGeodesic(GeoPointInterface from, GeoPointInterface to) {
  final lat1 = toRadians(from.latitude);
  final lat2 = toRadians(to.latitude);
  final lon1 = toRadians(from.longitude);
  final lon2 = toRadians(to.longitude);
  final longitudeDifference = lon2 - lon1;
  final reducedLatitude1 = math.atan((1 - _flattening) * math.tan(lat1));
  final reducedLatitude2 = math.atan((1 - _flattening) * math.tan(lat2));
  final sinU1 = math.sin(reducedLatitude1);
  final cosU1 = math.cos(reducedLatitude1);
  final sinU2 = math.sin(reducedLatitude2);
  final cosU2 = math.cos(reducedLatitude2);

  var lambda = longitudeDifference;
  double lambdaP;
  var iterLimit = 100;
  var cosSqAlpha = 0.0;
  var sinSigma = 0.0;
  var cos2SigmaM = 0.0;
  var cosSigma = 0.0;
  var sigma = 0.0;

  do {
    final sinLambda = math.sin(lambda);
    final cosLambda = math.cos(lambda);
    sinSigma = math.sqrt(
      (cosU2 * sinLambda) * (cosU2 * sinLambda) +
          (cosU1 * sinU2 - sinU1 * cosU2 * cosLambda) *
              (cosU1 * sinU2 - sinU1 * cosU2 * cosLambda),
    );

    if (sinSigma == 0.0) {
      return (
        distance: 0.0,
        initialBearingRad: 0.0,
      );
    }

    cosSigma = sinU1 * sinU2 + cosU1 * cosU2 * cosLambda;
    sigma = math.atan2(sinSigma, cosSigma);
    final sinAlpha = cosU1 * cosU2 * sinLambda / sinSigma;
    cosSqAlpha = 1 - sinAlpha * sinAlpha;
    cos2SigmaM = cosSigma - 2 * sinU1 * sinU2 / cosSqAlpha;
    if (!cos2SigmaM.isFinite) cos2SigmaM = 0.0;

    final correctionFactor = _flattening /
        16 *
        cosSqAlpha *
        (4 + _flattening * (4 - 3 * cosSqAlpha));
    lambdaP = lambda;
    lambda = longitudeDifference +
        (1 - correctionFactor) *
            _flattening *
            sinAlpha *
            (sigma +
                correctionFactor *
                    sinSigma *
                    (cos2SigmaM +
                        correctionFactor *
                            cosSigma *
                            (-1 + 2 * cos2SigmaM * cos2SigmaM)));
    iterLimit -= 1;
  } while ((lambda - lambdaP).abs() > 1e-12 && iterLimit > 0);

  if (iterLimit == 0) return _sphericalFallbackInverse(from, to);

  final uSq = cosSqAlpha *
      (Earth.RADIUS_METERS * Earth.RADIUS_METERS -
          _semiMinorAxis * _semiMinorAxis) /
      (_semiMinorAxis * _semiMinorAxis);
  final ellipsoidFactor =
      1 + uSq / 16384 * (4096 + uSq * (-768 + uSq * (320 - 175 * uSq)));
  final correctionTerm =
      uSq / 1024 * (256 + uSq * (-128 + uSq * (74 - 47 * uSq)));
  final deltaSigma = correctionTerm *
      sinSigma *
      (cos2SigmaM +
          correctionTerm /
              4 *
              (cosSigma * (-1 + 2 * cos2SigmaM * cos2SigmaM) -
                  correctionTerm /
                      6 *
                      cos2SigmaM *
                      (-3 + 4 * sinSigma * sinSigma) *
                      (-3 + 4 * cos2SigmaM * cos2SigmaM)));

  final distance = _semiMinorAxis * ellipsoidFactor * (sigma - deltaSigma);
  final initialBearingRad = math.atan2(
    cosU2 * math.sin(lambda),
    cosU1 * sinU2 - sinU1 * cosU2 * math.cos(lambda),
  );

  return (
    distance: distance,
    initialBearingRad: initialBearingRad,
  );
}

GeoPoint _directGeodesic(
    {required GeoPointInterface origin,
    required double distance,
    required double initialBearingRad,
    required double altitude}) {
  final lat1 = toRadians(origin.latitude);
  final lon1 = toRadians(origin.longitude);
  final alpha1 = initialBearingRad;
  final sinAlpha1 = math.sin(alpha1);
  final cosAlpha1 = math.cos(alpha1);

  final tanU1 = (1 - _flattening) * math.tan(lat1);
  final cosU1 = 1 / math.sqrt(1 + tanU1 * tanU1);
  final sinU1 = tanU1 * cosU1;
  final sigma1 = math.atan2(tanU1, cosAlpha1);
  final sinAlpha = cosU1 * sinAlpha1;
  final cosSqAlpha = 1 - sinAlpha * sinAlpha;
  final uSq = cosSqAlpha *
      (Earth.RADIUS_METERS * Earth.RADIUS_METERS -
          _semiMinorAxis * _semiMinorAxis) /
      (_semiMinorAxis * _semiMinorAxis);
  final ellipsoidFactor =
      1 + uSq / 16384 * (4096 + uSq * (-768 + uSq * (320 - 175 * uSq)));
  final correctionTerm =
      uSq / 1024 * (256 + uSq * (-128 + uSq * (74 - 47 * uSq)));

  var sigma = distance / (_semiMinorAxis * ellipsoidFactor);
  double sigmaP;
  var cos2SigmaM = 0.0;
  var sinSigma = 0.0;
  var cosSigma = 0.0;
  // ios-sdk と同じく非収束の病的入力での無限ループを防ぐ反復上限。
  var iterLimit = 1000;

  do {
    cos2SigmaM = math.cos(2 * sigma1 + sigma);
    sinSigma = math.sin(sigma);
    cosSigma = math.cos(sigma);
    final deltaSigma = correctionTerm *
        sinSigma *
        (cos2SigmaM +
            correctionTerm /
                4 *
                (cosSigma * (-1 + 2 * cos2SigmaM * cos2SigmaM) -
                    correctionTerm /
                        6 *
                        cos2SigmaM *
                        (-3 + 4 * sinSigma * sinSigma) *
                        (-3 + 4 * cos2SigmaM * cos2SigmaM)));
    sigmaP = sigma;
    sigma = distance / (_semiMinorAxis * ellipsoidFactor) + deltaSigma;
    iterLimit--;
  } while ((sigma - sigmaP).abs() > 1e-12 && iterLimit > 0);

  final tmp = sinU1 * sinSigma - cosU1 * cosSigma * cosAlpha1;
  final lat2 = math.atan2(
    sinU1 * cosSigma + cosU1 * sinSigma * cosAlpha1,
    (1 - _flattening) * math.sqrt(sinAlpha * sinAlpha + tmp * tmp),
  );
  final lambda = math.atan2(
    sinSigma * sinAlpha1,
    cosU1 * cosSigma - sinU1 * sinSigma * cosAlpha1,
  );
  final correctionFactor =
      _flattening / 16 * cosSqAlpha * (4 + _flattening * (4 - 3 * cosSqAlpha));
  final longitudeDifference = lambda -
      (1 - correctionFactor) *
          _flattening *
          sinAlpha *
          (sigma +
              correctionFactor *
                  sinSigma *
                  (cos2SigmaM +
                      correctionFactor *
                          cosSigma *
                          (-1 + 2 * cos2SigmaM * cos2SigmaM)));
  final lon2 = lon1 + longitudeDifference;

  return GeoPoint(
    latitude: toDegrees(lat2),
    longitude: _normalizeLng(toDegrees(lon2)),
    altitude: altitude,
  );
}

abstract final class WGS84Geodesic {
  static List<GeoPointInterface> createInterpolatePoints(
          List<GeoPointInterface> points,
          {double maxSegmentLength = 10000}) =>
      densifyAlongGeodesic(points, maxSegmentLength);

  static (GeoPointInterface, double)? pointOnLineOrNull({
    required GeoPointInterface from,
    required GeoPointInterface to,
    required GeoPointInterface position,
    required double thresholdMeters,
  }) =>
      geodesicPointOnLineOrNull(from, to, position, thresholdMeters);

  static double computeDistanceBetween(
      GeoPointInterface from, GeoPointInterface to) {
    return _inverseGeodesic(from, to).distance;
  }

  static double computeHeading(GeoPointInterface from, GeoPointInterface to) {
    return toDegrees(_inverseGeodesic(from, to).initialBearingRad);
  }

  static GeoPoint computeOffset(
      {required GeoPointInterface origin,
      required double distance,
      required double heading}) {
    return _directGeodesic(
      origin: origin,
      distance: distance,
      initialBearingRad: toRadians(heading),
      altitude: origin.altitude ?? 0.0,
    );
  }

  static GeoPoint? computeOffsetOrigin(
      {required GeoPointInterface to,
      required double distance,
      required double heading}) {
    final reverseHeading = (heading + 180).remainder(360);
    return computeOffset(
        origin: to, distance: distance, heading: reverseHeading);
  }

  static double computeLength(List<GeoPointInterface> path) {
    if (path.length < 2) return 0.0;

    var length = 0.0;
    for (var i = 1; i < path.length; i += 1) {
      length += computeDistanceBetween(path[i - 1], path[i]);
    }

    return length;
  }

// ── Ellipsoidal (authalic-sphere) polygon area ──────────────────────────────
// Geodetic latitudes are mapped to authalic latitudes on the equal-area sphere
// of radius _authalicRadius (which reproduces the exact WGS84 surface area), then
// the spherical-excess formula is applied. This accounts for flattening — unlike
// the sphere-based Spherical.computeArea — and matches the ellipsoidal area to
// well under 0.01% for typical polygons. Edges are treated as authalic-sphere
// arcs; the higher-order geodesic-edge terms of Karney's exact method are omitted.
  static const _eccentricitySq = _flattening * (2 - _flattening);
  static final _eccentricity = math.sqrt(_eccentricitySq);
  static final _authalicQp = 1 -
      ((1 - _eccentricitySq) / (2 * _eccentricity)) *
          math.log((1 - _eccentricity) / (1 + _eccentricity));
  static final _authalicRadius =
      Earth.RADIUS_METERS * math.sqrt(_authalicQp / 2);

  static double _authalicSinLatitude(double latitudeDeg) {
    final sinPhi = math.sin(toRadians(latitudeDeg));
    final q = (1 - _eccentricitySq) *
        (sinPhi / (1 - _eccentricitySq * sinPhi * sinPhi) -
            (1 / (2 * _eccentricity)) *
                math.log((1 - _eccentricity * sinPhi) /
                    (1 + _eccentricity * sinPhi)));
    return q / _authalicQp;
  }

/**
 * Ellipsoidal (authalic-sphere) signed area of a closed path in square meters.
 * The sign follows `Spherical.computeSignedArea`: positive for a clockwise ring,
 * negative for a counter-clockwise ring (as seen on a north-up map).
 */
  static double computeSignedArea(List<GeoPointInterface> path) {
    if (path.length < 3) return 0.0;

    var area = 0.0;
    final pointCount = path.length;
    for (var i = 0; i < pointCount; i += 1) {
      final j = (i + 1) % pointCount;
      final sinXi1 = _authalicSinLatitude(path[i].latitude);
      final sinXi2 = _authalicSinLatitude(path[j].latitude);
      final deltaLng = toRadians(path[j].longitude - path[i].longitude);
      area += deltaLng * (2 + sinXi1 + sinXi2);
    }

    return area * _authalicRadius * _authalicRadius / 2.0;
  }

  static double computeArea(List<GeoPointInterface> path) {
    return computeSignedArea(path).abs();
  }

  static GeoPoint interpolate(
      {required GeoPointInterface from,
      required GeoPointInterface to,
      required double fraction}) {
    final line = _inverseGeodesic(from, to);
    return _directGeodesic(
      origin: from,
      distance: line.distance * fraction,
      initialBearingRad: line.initialBearingRad,
      altitude: _interpolateAltitude(from: from, to: to, fraction: fraction),
    );
  }
}
