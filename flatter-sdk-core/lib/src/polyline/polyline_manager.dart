import 'dart:math' as math;

import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import '../map/map_camera_position_base.dart';
import '../spherical/calculate_meters_per_pixel.dart';
import '../spherical/planar.dart';
import '../spherical/wgs84_geodesic.dart';
import 'polyline.dart';
import 'polyline_entity.dart';

class PolylineHitResult<ActualPolyline> {
  const PolylineHitResult({required this.entity, required this.closestPoint});
  final PolylineEntityInterface<ActualPolyline> entity;
  final GeoPointInterface closestPoint;
}

abstract interface class PolylineManagerInterface<ActualPolyline> {
  void registerEntity(PolylineEntityInterface<ActualPolyline> entity);
  PolylineEntityInterface<ActualPolyline>? removeEntity(String id);
  PolylineEntityInterface<ActualPolyline>? getEntity(String id);
  bool hasEntity(String id);
  List<PolylineEntityInterface<ActualPolyline>> allEntities();
  void clear();
  PolylineHitResult<ActualPolyline>? find(GeoPointInterface position,
      {MapCameraPosition? cameraPosition});
}

typedef _LineBox = ({
  double minLat,
  double maxLat,
  double minLng,
  double maxLng
});

class PolylineManager<ActualPolyline>
    implements PolylineManagerInterface<ActualPolyline> {
  PolylineManager({this.density = 1});

  final double density;
  final _entities = <String, PolylineEntityInterface<ActualPolyline>>{};
  final _boxes = <String, _LineBox>{};

  @override
  void registerEntity(PolylineEntityInterface<ActualPolyline> entity) {
    final state = entity.state;
    _entities[state.id] = entity;
    final box = _boxOf(state);
    if (box == null) {
      _boxes.remove(state.id);
    } else {
      _boxes[state.id] = box;
    }
  }

  @override
  PolylineEntityInterface<ActualPolyline>? removeEntity(String id) {
    _boxes.remove(id);
    return _entities.remove(id);
  }

  @override
  PolylineEntityInterface<ActualPolyline>? getEntity(String id) =>
      _entities[id];
  @override
  bool hasEntity(String id) => _entities.containsKey(id);
  @override
  List<PolylineEntityInterface<ActualPolyline>> allEntities() =>
      _entities.values.toList();

  @override
  void clear() {
    _entities.clear();
    _boxes.clear();
  }

  @override
  PolylineHitResult<ActualPolyline>? find(GeoPointInterface position,
      {MapCameraPosition? cameraPosition}) {
    final visibleBounds = cameraPosition?.visibleRegion?.bounds;
    final mpp = calculateMetersPerPixel(
        latitude: position.latitude, zoom: cameraPosition?.zoom ?? 0);
    final lngScale =
        math.max(0.01, math.cos(position.latitude * math.pi / 180));
    var bestDistance = double.infinity;
    PolylineHitResult<ActualPolyline>? best;
    for (final entity in _entities.values) {
      final state = entity.state;
      if (!state.clickable) continue;
      final reach = mpp * density * (14 + state.strokeWidth / 2);
      final box = _boxes[state.id];
      if (box != null) {
        final dLat = reach / 111000;
        final dLng = dLat / lngScale;
        if (position.latitude < box.minLat - dLat ||
            position.latitude > box.maxLat + dLat ||
            position.longitude < box.minLng - dLng ||
            position.longitude > box.maxLng + dLng) continue;
      }
      final hitTest = state.geodesic
          ? WGS84Geodesic.pointOnLineOrNull
          : Planar.pointOnLineOrNull;
      for (var i = 1; i < state.points.length; i++) {
        final from = state.points[i - 1];
        final to = state.points[i];
        if (visibleBounds != null &&
            !visibleBounds.intersects(GeoRectBounds()
              ..extend(from)
              ..extend(to))) continue;
        final hit = hitTest(
            from: from, to: to, position: position, thresholdMeters: reach);
        if (hit != null && hit.$2 < bestDistance) {
          bestDistance = hit.$2;
          best = PolylineHitResult(entity: entity, closestPoint: hit.$1);
        }
      }
    }
    return best;
  }

  static _LineBox? _boxOf(PolylineState state) {
    if (state.geodesic || state.points.isEmpty) return null;
    var minLat = double.infinity;
    var maxLat = -double.infinity;
    var minLng = double.infinity;
    var maxLng = -double.infinity;
    for (final point in state.points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }
    return maxLng - minLng >= 180
        ? null
        : (minLat: minLat, maxLat: maxLat, minLng: minLng, maxLng: maxLng);
  }
}
