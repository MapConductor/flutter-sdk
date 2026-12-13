import '../features/geo_point.dart';
import '../map/map_camera_position_base.dart';
import '../spherical/calculate_meters_per_pixel.dart';
import '../spherical/spherical.dart';
import 'circle_entity.dart';
import 'circle.dart';
import 'circle_tiler.dart';
import 'circle_tile_geometry.dart' show effectiveZIndex;

abstract interface class CircleManagerInterface<ActualCircle> {
  void registerEntity(CircleEntityInterface<ActualCircle> entity);
  CircleEntityInterface<ActualCircle>? removeEntity(String id);
  CircleEntityInterface<ActualCircle>? getEntity(String id);
  bool hasEntity(String id);
  List<CircleEntityInterface<ActualCircle>> allEntities();
  List<CircleEntityInterface<ActualCircle>> nativeEntities();
  bool setTiledSource(CircleTiler? source);
  void clear();
  CircleEntityInterface<ActualCircle>? find(GeoPointInterface position,
      {MapCameraPosition? cameraPosition});
}

class CircleManager<ActualCircle>
    implements CircleManagerInterface<ActualCircle> {
  final _entities = <String, CircleEntityInterface<ActualCircle>>{};

  CircleTiler? _tiledSource;
  @override
  bool setTiledSource(CircleTiler? source) {
    _tiledSource = source;
    return true;
  }

  CircleEntityInterface<ActualCircle> _tiledEntity(CircleState state) =>
      CircleEntity<ActualCircle>(circle: null, state: state);
  @override
  void registerEntity(CircleEntityInterface<ActualCircle> entity) {
    final id = entity.state.id;
    if (entity.circle == null && _tiledSource?.isTiled(id) == true) {
      _entities.remove(id);
      return;
    }
    _entities[id] = entity;
  }

  void updateEntity(CircleEntityInterface<ActualCircle> entity) =>
      registerEntity(entity);

  @override
  CircleEntityInterface<ActualCircle>? removeEntity(String id) {
    final removed = _entities.remove(id);
    if (removed != null) return removed;
    final source = _tiledSource;
    final state = source?.state(id);
    if (state == null) return null;
    source!.remove(id);
    return _tiledEntity(state);
  }

  @override
  CircleEntityInterface<ActualCircle>? getEntity(String id) {
    final entity = _entities[id];
    if (entity != null) return entity;
    final state = _tiledSource?.state(id);
    return state == null ? null : _tiledEntity(state);
  }

  @override
  bool hasEntity(String id) =>
      _entities.containsKey(id) || _tiledSource?.isTiled(id) == true;
  @override
  List<CircleEntityInterface<ActualCircle>> allEntities() {
    final result = nativeEntities();
    _tiledSource?.visitStates((state) {
      if (!_entities.containsKey(state.id)) result.add(_tiledEntity(state));
    });
    return result;
  }

  @override
  List<CircleEntityInterface<ActualCircle>> nativeEntities() =>
      _entities.values.toList();
  @override
  void clear() {
    _entities.clear();
    _tiledSource = null;
  }

  @override
  CircleEntityInterface<ActualCircle>? find(GeoPointInterface position,
      {MapCameraPosition? cameraPosition}) {
    final mpp = cameraPosition == null
        ? 0.0
        : calculateMetersPerPixel(
            latitude: position.latitude, zoom: cameraPosition.zoom);
    CircleEntityInterface<ActualCircle>? best;
    var bestZ = -2147483648;
    var bestDistance = double.infinity;
    CircleState? bestState;
    void consider(
        CircleState state, CircleEntityInterface<ActualCircle>? entity) {
      if (!state.clickable) return;
      final reach = state.radiusMeters + mpp * state.strokeWidth / 2;
      if (!(reach >= 0) ||
          (state.center.latitude - position.latitude).abs() > reach / 110000)
        return;
      final distance = Spherical.computeDistanceBetween(state.center, position);
      if (distance > reach) return;
      final z = effectiveZIndex(state);
      if (bestState == null ||
          z > bestZ ||
          (z == bestZ && distance < bestDistance)) {
        best = entity;
        bestState = state;
        bestZ = z;
        bestDistance = distance;
      }
    }

    for (final entity in _entities.values) {
      consider(entity.state, entity);
    }
    final candidates =
        _tiledSource?.states(position.latitude, position.longitude, mpp);
    if (candidates != null) {
      for (final state in candidates) {
        if (!_entities.containsKey(state.id)) consider(state, null);
      }
    }
    return best ?? (bestState == null ? null : _tiledEntity(bestState!));
  }
}
