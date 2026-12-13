import 'dart:math' as math;
import 'geo_point.dart';

class GeoRectBounds {
  GeoRectBounds({GeoPoint? southWest, GeoPoint? northEast})
      : _southWest = southWest,
        _northEast = northEast;

  GeoPoint? _southWest;
  GeoPoint? _northEast;

  GeoPoint? get southWest => _southWest;
  GeoPoint? get northEast => _northEast;
  bool get isEmpty => southWest == null || northEast == null;

  GeoPoint? get center {
    if (isEmpty) return null;
    final sw = southWest!.wrap();
    final ne = northEast!.wrap();
    final east =
        ne.longitude < sw.longitude ? ne.longitude + 360 : ne.longitude;
    final longitude = (sw.longitude + east) / 2;
    return GeoPoint.fromLatLong((sw.latitude + ne.latitude) / 2,
        longitude > 180 ? longitude - 360 : longitude);
  }

  void extend(GeoPointInterface point) {
    final p = GeoPoint.from(point).wrap();
    final sw = southWest ?? northEast;
    final ne = northEast ?? southWest;
    if (sw == null || ne == null) {
      _southWest = _northEast = GeoPoint.from(p);
      return;
    }
    var west = sw.longitude;
    var east = ne.longitude;
    if (isEmpty) {
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
    } else {
      if (west > 0 && east < 0) {
        if (p.longitude > 0) {
          west = math.min(west, p.longitude);
        } else {
          east = math.max(east, p.longitude);
        }
      } else {
        west = math.min(west, p.longitude);
        east = math.max(east, p.longitude);
      }
      if ((east - west) % 360 > 180) (west, east) = (east, west);
    }
    _southWest =
        GeoPoint(latitude: math.min(sw.latitude, p.latitude), longitude: west);
    _northEast =
        GeoPoint(latitude: math.max(ne.latitude, p.latitude), longitude: east);
  }

  bool contains(GeoPointInterface point) {
    if (isEmpty) return false;
    final p = GeoPoint.from(point).wrap();
    final sw = southWest!.wrap();
    final ne = northEast!.wrap();
    if (!(sw.latitude <= p.latitude && p.latitude <= ne.latitude)) return false;
    return sw.longitude <= ne.longitude
        ? p.longitude >= sw.longitude && p.longitude <= ne.longitude
        : p.longitude >= sw.longitude || p.longitude <= ne.longitude;
  }

  List<(double, double)> _longitudeIntervals() {
    final west = southWest!.wrap().longitude;
    final east = northEast!.wrap().longitude;
    return west <= east && east - west <= 180
        ? [(west, east)]
        : [(west, 180), (-180, east)];
  }

  bool intersects(GeoRectBounds other) {
    if (isEmpty || other.isEmpty) return false;
    const epsilon = 1e-9;
    if (northEast!.wrap().latitude <
            other.southWest!.wrap().latitude - epsilon ||
        other.northEast!.wrap().latitude <
            southWest!.wrap().latitude - epsilon) {
      return false;
    }
    final otherIntervals = other._longitudeIntervals();
    return _longitudeIntervals()
        .any((a) => otherIntervals.any((b) => a.$1 <= b.$2 && a.$2 >= b.$1));
  }

  GeoRectBounds union(GeoRectBounds other) {
    if (other.isEmpty) return this;
    if (isEmpty) {
      _southWest = other.southWest;
      _northEast = other.northEast;
      return this;
    }
    return GeoRectBounds(southWest: southWest, northEast: northEast)
      ..extend(other.southWest!.wrap())
      ..extend(other.northEast!.wrap());
  }

  GeoRectBounds expandedByDegrees(double latPad, double lonPad) {
    if (isEmpty) return this;
    final sw = southWest!.wrap();
    final ne = northEast!.wrap();
    var west = _normalizeLongitude(sw.longitude - lonPad);
    var east = _normalizeLongitude(ne.longitude + lonPad);
    if ((east - west) % 360 > 180) (west, east) = (east, west);
    return GeoRectBounds(
      southWest: GeoPoint(
          latitude: (sw.latitude - latPad).clamp(-90.0, 90.0), longitude: west),
      northEast: GeoPoint(
          latitude: (ne.latitude + latPad).clamp(-90.0, 90.0), longitude: east),
    );
  }

  GeoPoint? toSpan() {
    if (isEmpty) return null;
    final sw = southWest!.wrap();
    final ne = northEast!.wrap();
    final span = (ne.longitude - sw.longitude) % 360;
    return GeoPoint.fromLatLong(
        ne.latitude - sw.latitude, span == 0 ? 360 : span);
  }

  bool equals(GeoRectBounds other) =>
      southWest == other.southWest && northEast == other.northEast;

  String toUrlValue([int precision = 6]) {
    if (isEmpty) return '1.0,180.0,-1.0,-180.0';
    final sw = southWest!.wrap();
    final ne = northEast!.wrap();
    return [sw.latitude, sw.longitude, ne.latitude, ne.longitude]
        .map((value) => value.toStringAsFixed(precision))
        .join(',');
  }

  @override
  String toString() => isEmpty
      ? '((1, 180), (-1, -180))'
      : '((${southWest!.latitude}, ${southWest!.longitude}), (${northEast!.latitude}, ${northEast!.longitude}))';
}

double _normalizeLongitude(double value) => (value + 180) % 360 - 180;
