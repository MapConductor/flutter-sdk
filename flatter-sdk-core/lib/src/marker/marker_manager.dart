import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import '../geocell/hex_geocell_interface.dart';
import '../geocell/hex_geocell_impl.dart';
import '../spherical/calculate_meters_per_pixel.dart';
import 'marker_entity.dart';
import 'marker_grid_index.dart';

typedef MarkerManagerStats = ({
  int entityCount,
  bool hasSpatialIndex,
  bool spatialIndexInitialized,
  int estimatedMemoryKB
});

class MarkerManager<ActualMarker> {
  MarkerManager({HexGeocellInterface? geocell, this.minMarkerCount = 2000})
      : geocell = geocell ?? HexGeocell.defaultGeocell();

  factory MarkerManager.defaultManager(
          {HexGeocellInterface? geocell, int minMarkerCount = 2000}) =>
      MarkerManager(geocell: geocell, minMarkerCount: minMarkerCount);

  final HexGeocellInterface geocell;
  final int minMarkerCount;
  bool _destroyed = false;
  final _entities = <String, MarkerEntityInterface<ActualMarker>>{};
  late final _index = MarkerGridIndex<ActualMarker>(() => _entities.values);
  int _revision = 0;
  int get revision => _revision;

  void registerEntity(MarkerEntityInterface<ActualMarker> entity) =>
      _store(entity, true);

  /// Rebind callbacks for unchanged tile geometry without invalidating its cache.
  void rebindEntity(MarkerEntityInterface<ActualMarker> entity) =>
      _store(entity, false);

  void _store(MarkerEntityInterface<ActualMarker> entity, bool drawingChanged) {
    if (_destroyed) return;
    final id = entity.state.id;
    final previous = _entities[id];
    _entities[id] = entity;
    if (previous == null) {
      _index.add(entity);
    } else {
      _index.replace(previous, entity);
    }
    if (drawingChanged) _revision++;
  }

  void updateEntity(MarkerEntityInterface<ActualMarker> entity) =>
      registerEntity(entity);

  double metersPerPixel(GeoPointInterface position, double zoom, double pixels,
          {int tileSize = 256}) =>
      calculateMetersPerPixel(
          latitude: position.latitude,
          zoom: zoom,
          tileSize: tileSize.toDouble()) *
      pixels;

  MarkerEntityInterface<ActualMarker>? removeEntity(String id) {
    final removed = _entities.remove(id);
    if (removed != null) {
      _index.remove(removed);
      _revision++;
    }
    return removed;
  }

  MarkerEntityInterface<ActualMarker>? getEntity(String id) => _entities[id];
  bool hasEntity(String id) => _entities.containsKey(id);
  List<MarkerEntityInterface<ActualMarker>> allEntities() =>
      _entities.values.toList();

  List<MarkerEntityInterface<ActualMarker>> findMarkersInBounds(
      GeoRectBounds bounds,
      [double? minSeparationDegrees]) {
    if (_destroyed || bounds.isEmpty) return [];
    if (_entities.length > minMarkerCount) {
      if (minSeparationDegrees != null) {
        final thinned = _index.inBoundsThinned(bounds, minSeparationDegrees);
        if (thinned != null) return thinned;
      }
      return _index.inBounds(bounds);
    }
    return _entities.values
        .where((entity) => bounds.contains(entity.state.position))
        .toList();
  }

  MarkerEntityInterface<ActualMarker>? findNearest(GeoPointInterface position) {
    if (_destroyed) return null;
    if (_entities.length > minMarkerCount) return _index.nearest(position);
    MarkerEntityInterface<ActualMarker>? nearest;
    var best = double.infinity;
    for (final entity in _entities.values) {
      final p = entity.state.position;
      final dx = p.latitude - position.latitude,
          dy = p.longitude - position.longitude;
      final distance = dx * dx + dy * dy;
      if (nearest == null || distance < best) {
        best = distance;
        nearest = entity;
      }
    }
    return nearest;
  }

  MarkerEntityInterface<ActualMarker>? findNearestMarker(
          GeoPointInterface position) =>
      findNearest(position);

  /// Uses the same per-entry estimate as Android, not a heap measurement.
  MarkerManagerStats getMemoryStats() => (
        entityCount: _entities.length,
        hasSpatialIndex: true,
        spatialIndexInitialized: _index.isBuilt,
        estimatedMemoryKB:
            (_entities.length * (64 + 200) + _index.estimatedBytes()) ~/ 1024,
      );

  void destroy() {
    if (_destroyed) return;
    clear();
    _destroyed = true;
  }

  void clear() {
    if (_destroyed) return;
    _entities.clear();
    _index.invalidate();
    _revision++;
  }
}
