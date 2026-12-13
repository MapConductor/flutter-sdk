import 'dart:math' as math;

import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import 'marker_entity.dart';
import 'marker_grid.dart';

class _Entry<ActualMarker> {
  _Entry(this.key, this.sequence, this.entity);
  final int key;
  final int sequence;
  MarkerEntityInterface<ActualMarker> entity;
}

/// Morton-ordered marker snapshots. Coarser cells are contiguous key ranges.
class MarkerGridIndex<ActualMarker> {
  MarkerGridIndex(this._source);

  final Iterable<MarkerEntityInterface<ActualMarker>> Function() _source;
  final _byId = <String, _Entry<ActualMarker>>{};
  List<_Entry<ActualMarker>> _ordered = [];
  bool _dirty = true;
  bool _orderDirty = false;
  int _sequence = 0;

  bool get isBuilt => !_dirty;
  int estimatedBytes() => (_ordered.length + _byId.length) * 8;

  void invalidate() {
    _dirty = true;
    _byId.clear();
    _ordered = [];
    _orderDirty = false;
  }

  void add(MarkerEntityInterface<ActualMarker> entity) {
    if (!_dirty) _file(entity);
  }

  void _file(MarkerEntityInterface<ActualMarker> entity) {
    final position = entity.state.position;
    if (!position.latitude.isFinite || !position.longitude.isFinite) return;
    final id = entity.state.id;
    final key = MarkerGrid.mortonKeyFor(position);
    final previous = _byId[id];
    if (previous != null && previous.key == key) {
      previous.entity = entity;
    } else {
      _byId[id] = _Entry(key, _sequence++, entity);
      _orderDirty = true;
    }
  }

  void remove(MarkerEntityInterface<ActualMarker> entity) {
    if (!_dirty && identical(_byId[entity.state.id]?.entity, entity)) {
      _byId.remove(entity.state.id);
      _orderDirty = true;
    }
  }

  void replace(MarkerEntityInterface<ActualMarker> previous,
      MarkerEntityInterface<ActualMarker> entity) {
    if (_dirty) return;
    if (previous.state.id != entity.state.id ||
        !entity.state.position.latitude.isFinite ||
        !entity.state.position.longitude.isFinite) remove(previous);
    _file(entity);
  }

  void _rebuildIfNeeded() {
    if (_dirty) {
      _byId.clear();
      _sequence = 0;
      for (final entity in _source()) {
        _file(entity);
      }
      _dirty = false;
      _orderDirty = true;
    }
    if (_orderDirty) {
      _ordered = _byId.values.toList()
        ..sort((a, b) {
          final key = a.key.compareTo(b.key);
          return key == 0 ? a.sequence.compareTo(b.sequence) : key;
        });
      _orderDirty = false;
    }
  }

  int _lowerBound(int key) {
    var low = 0;
    var high = _ordered.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_ordered[middle].key < key) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  void _forEachCell(int key, int level,
      void Function(MarkerEntityInterface<ActualMarker>) visit) {
    final multiplier = math.pow(4, MarkerGrid.GRID_DEPTH - level).toInt();
    final end = (key + 1) * multiplier;
    for (var i = _lowerBound(key * multiplier);
        i < _ordered.length && _ordered[i].key < end;
        i++) {
      visit(_ordered[i].entity);
    }
  }

  List<MarkerEntityInterface<ActualMarker>> inBounds(GeoRectBounds bounds) {
    final sw = bounds.southWest;
    final ne = bounds.northEast;
    if (sw == null || ne == null) return [];
    final span = MarkerGrid.eastwardSpan(sw.longitude, ne.longitude);
    final level = MarkerGrid.queryLevel(ne.latitude - sw.latitude, span);
    final latFrom = MarkerGrid.latCell(sw.latitude, level);
    final latTo = MarkerGrid.latCell(ne.latitude, level);
    if (latTo < latFrom) return [];
    final (walkStart, walkCount) =
        MarkerGrid.columnWalk(sw.longitude, span, level);
    _rebuildIfNeeded();
    final found = <MarkerEntityInterface<ActualMarker>>[];
    for (var row = latFrom; row <= latTo; row++) {
      for (var col = 0; col < walkCount; col++) {
        final key = MarkerGrid.morton(
            row, MarkerGrid.wrap(walkStart + col, level), level);
        _forEachCell(key, level, (entity) {
          final position = entity.state.position;
          if (span == 360
              ? position.latitude >= sw.latitude &&
                  position.latitude <= ne.latitude
              : bounds.contains(position)) {
            found.add(entity);
          }
        });
      }
    }
    return found;
  }

  List<MarkerEntityInterface<ActualMarker>>? inBoundsThinned(
      GeoRectBounds bounds, double minSeparationDegrees) {
    final level = MarkerGrid.levelForSeparation(minSeparationDegrees);
    final sw = bounds.southWest;
    final ne = bounds.northEast;
    if (level == null || sw == null || ne == null) return null;
    final span = MarkerGrid.eastwardSpan(sw.longitude, ne.longitude);
    final first = MarkerGrid.latCell(sw.latitude, level);
    final last = MarkerGrid.latCell(ne.latitude, level);
    final (walkStart, walkCount) =
        MarkerGrid.columnWalk(sw.longitude, span, level);
    if ((last - first + 1) * walkCount > 262144) return null;
    final multiplier = math.pow(4, MarkerGrid.GRID_DEPTH - level).toInt();
    _rebuildIfNeeded();
    final found = <MarkerEntityInterface<ActualMarker>>[];
    for (var row = first; row <= last; row++) {
      for (var col = 0; col < walkCount; col++) {
        final key = MarkerGrid.morton(
            row, MarkerGrid.wrap(walkStart + col, level), level);
        final at = _lowerBound((key + 1) * multiplier) - 1;
        if (at >= 0 && _ordered[at].key >= key * multiplier) {
          found.add(_ordered[at].entity);
        }
      }
    }
    return found;
  }

  MarkerEntityInterface<ActualMarker>? nearest(GeoPointInterface position) {
    if (!position.latitude.isFinite || !position.longitude.isFinite)
      return null;
    _rebuildIfNeeded();
    if (_ordered.isEmpty) return null;

    const level = 15;
    const maxRings = 100;
    final latitude = MarkerGrid.latCell(position.latitude, level);
    final longitude = MarkerGrid.lonCell(position.longitude, level);
    MarkerEntityInterface<ActualMarker>? nearest;
    var best = double.infinity;
    void measure(MarkerEntityInterface<ActualMarker> entity) {
      final point = entity.state.position;
      final lat = point.latitude - position.latitude;
      final lon = point.longitude - position.longitude;
      final distance = lat * lat + lon * lon;
      if (distance < best) {
        nearest = entity;
        best = distance;
      }
    }

    void visit(int row, int col) {
      if (row < 0 || row >= MarkerGrid.rows(level)) return;
      _forEachCell(MarkerGrid.morton(row, MarkerGrid.wrap(col, level), level),
          level, measure);
    }

    visit(latitude, longitude);
    for (var ring = 1; ring <= maxRings && best != 0; ring++) {
      for (var offset = -ring; offset <= ring; offset++) {
        visit(latitude - ring, longitude + offset);
        visit(latitude + ring, longitude + offset);
      }
      for (var offset = -ring + 1; offset < ring; offset++) {
        visit(latitude + offset, longitude - ring);
        visit(latitude + offset, longitude + ring);
      }
      final reach = ring * MarkerGrid.cellSize(level);
      if (reach * reach >= best) break;
    }
    if (nearest == null) _source().forEach(measure);
    return nearest;
  }
}
