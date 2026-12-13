import 'dart:math' as math;
import '../math_ext.dart';

abstract interface class GeoPointInterface {
  double get latitude;
  double get longitude;
  double? get altitude;
  GeoPointInterface wrap();
}

/// The two camera destinations accepted by MapViewState.moveCameraTo.
abstract interface class CameraTarget {}

class GeoPoint implements GeoPointInterface, CameraTarget {
  const GeoPoint(
      {required this.latitude, required this.longitude, this.altitude = 0});
  const GeoPoint.fromLatLong(double latitude, double longitude)
      : this(latitude: latitude, longitude: longitude);
  const GeoPoint.fromLongLat(double longitude, double latitude)
      : this(latitude: latitude, longitude: longitude);

  factory GeoPoint.from(GeoPointInterface position) => position is GeoPoint
      ? position
      : GeoPoint(
          latitude: position.latitude,
          longitude: position.longitude,
          altitude: position.altitude ?? 0);

  @override
  final double latitude;
  @override
  final double longitude;
  @override
  final double altitude;

  @override
  GeoPointInterface wrap() {
    var wrappedLatitude = latitude;
    var wrappedLongitude = longitude;
    if (latitude > 90) {
      wrappedLatitude = -90 + (latitude - 90);
      wrappedLongitude += 180;
    } else if (latitude < -90) {
      wrappedLatitude = 90 - (-90 - latitude);
      wrappedLongitude += 180;
    }
    return GeoPoint(
        latitude: wrappedLatitude,
        longitude: _longitude(wrappedLongitude),
        altitude: altitude);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GeoPoint &&
          (latitude - other.latitude).abs() < 1e-7 &&
          (longitude - other.longitude).abs() < 1e-7 &&
          (altitude - other.altitude).abs() < 1e-7;

  @override
  int get hashCode {
    var result = _longHash(latitude * 1e7);
    result = 31 * result + _longHash(longitude * 1e7);
    result = 31 * result + _longHash(altitude * 1e7);
    return _signedInt32(result);
  }

  GeoPoint copy({double? latitude, double? longitude, double? altitude}) =>
      GeoPoint(
          latitude: latitude ?? this.latitude,
          longitude: longitude ?? this.longitude,
          altitude: altitude ?? this.altitude);

  String toUrlValue([int precision = 6]) =>
      '${toFixed(latitude, precision)},${toFixed(longitude, precision)}';
}

extension GeoPointOperations on GeoPointInterface {
  bool isValid() =>
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  GeoPoint normalize() => GeoPoint(
        latitude: math.max(-90.0, math.min(90.0, latitude)),
        longitude: _longitude(longitude),
        altitude: altitude ?? 0,
      );
}

int _signedInt32(int value) {
  final unsigned = value % 4294967296;
  return unsigned >= 2147483648 ? unsigned - 4294967296 : unsigned;
}

int _longHash(double value) {
  final max = (BigInt.one << 63) - BigInt.one;
  final min = -(BigInt.one << 63);
  final truncated = value.isNaN
      ? BigInt.zero
      : value >= 9223372036854775808.0
          ? max
          : value <= -9223372036854775808.0
              ? min
              : BigInt.from(value);
  final low = (truncated ^ (truncated >> 32)).toUnsigned(32).toInt();
  return _signedInt32(low);
}

double _longitude(double value) =>
    ((value + 180).remainder(360) + 360).remainder(360) - 180;
