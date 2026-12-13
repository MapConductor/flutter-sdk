import 'dart:math' as math;

import '../features/geo_point.dart';
import '../geometry/overlay_geometry.dart';
import 'polygon_entity.dart';

abstract interface class PolygonManagerInterface<ActualPolygon> {
  void registerEntity(PolygonEntityInterface<ActualPolygon> entity);
  PolygonEntityInterface<ActualPolygon>? removeEntity(String id);
  PolygonEntityInterface<ActualPolygon>? getEntity(String id);
  bool hasEntity(String id);
  List<PolygonEntityInterface<ActualPolygon>> allEntities();
  void clear();
  PolygonEntityInterface<ActualPolygon>? find(GeoPointInterface position);
}

class PolygonManager<ActualPolygon>
    implements PolygonManagerInterface<ActualPolygon> {
  final _entities = <String, PolygonEntityInterface<ActualPolygon>>{};

  @override
  void registerEntity(PolygonEntityInterface<ActualPolygon> entity) =>
      _entities[entity.state.id] = entity;
  @override
  PolygonEntityInterface<ActualPolygon>? removeEntity(String id) =>
      _entities.remove(id);
  @override
  PolygonEntityInterface<ActualPolygon>? getEntity(String id) => _entities[id];
  @override
  bool hasEntity(String id) => _entities.containsKey(id);
  @override
  List<PolygonEntityInterface<ActualPolygon>> allEntities() =>
      _entities.values.toList();
  @override
  void clear() => _entities.clear();

  @override
  PolygonEntityInterface<ActualPolygon>? find(GeoPointInterface position) {
    final x = _normalizeLongitude(position.longitude);
    final y = position.latitude;
    PolygonEntityInterface<ActualPolygon>? best;
    for (final entity in _entities.values) {
      final state = entity.state;
      if (!state.clickable ||
          state.points.length < 3 ||
          (best != null && state.zIndex <= best.state.zIndex)) continue;
      if (_contains(x, y, _ring(state.points, state.geodesic)) &&
          !state.holes.any((hole) =>
              hole.length >= 3 &&
              _contains(x, y, _ring(hole, state.geodesic)))) {
        best = entity;
      }
    }
    return best;
  }

  static List<GeoPointInterface> _ring(
          List<GeoPointInterface> points, bool geodesic) =>
      geodesic ? densifyPolygonRing(points, geodesic: true) : points;

  static double _normalizeLongitude(double lon) => (lon + 180) % 360 - 180;

  static bool _contains(double x, double y, List<GeoPointInterface> ring) {
    final unwrapped = <(double, double)>[];
    var minX = double.infinity;
    var maxX = -double.infinity;
    var minY = double.infinity;
    var maxY = -double.infinity;
    for (final point in ring) {
      var lng = _normalizeLongitude(point.longitude);
      if (unwrapped.isEmpty) {
        lng += 360 * ((x - lng) / 360 + 0.5).floorToDouble();
      } else {
        final delta = lng - unwrapped.last.$1;
        if (delta > 180) lng -= 360 * ((delta + 180) / 360).floorToDouble();
        if (delta < -180) lng += 360 * ((-delta + 180) / 360).floorToDouble();
      }
      unwrapped.add((lng, point.latitude));
      minX = math.min(minX, lng);
      maxX = math.max(maxX, lng);
      minY = math.min(minY, point.latitude);
      maxY = math.max(maxY, point.latitude);
    }
    if (y < minY || y > maxY || x < minX - 1 || x > maxX + 1) return false;
    var windingNumber = 0;
    for (var i = 0; i < unwrapped.length; i++) {
      final (ax, ay) = unwrapped[i];
      final (bx, by) = unwrapped[(i + 1) % unwrapped.length];
      final dx = bx - ax;
      final dy = by - ay;
      final px = x - ax;
      final py = y - ay;
      final lengthSquared = dx * dx + dy * dy;
      final t = lengthSquared == 0
          ? 0.0
          : ((px * dx + py * dy) / lengthSquared).clamp(0.0, 1.0);
      final ex = x - (ax + t * dx);
      final ey = y - (ay + t * dy);
      if (ex * ex + ey * ey <= 1e-12) return true;
      final cross = dx * py - dy * px;
      if (ay <= y && by > y && cross > 0) windingNumber++;
      if (ay > y && by <= y && cross < 0) windingNumber--;
    }
    return windingNumber != 0;
  }
}
