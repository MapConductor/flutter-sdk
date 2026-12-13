import '../internal_map_conductor_api.dart';
import 'dart:typed_data';

import 'shape_tile_storage.dart';

const _cellSize = 1.0 / 4096.0;
const _maxFineCells = 256;
const _levelCount = 7;
const _keyStride = 1048576;

class _Level {
  const _Level(this.size, this.cells, this.groups);
  final double size;
  final Map<int, Int32List> cells;
  final Map<int, List<Int32List>>? groups;
}

/// A multiresolution index for shape bounds in normalized Web Mercator space.
@InternalMapConductorApi()
class ShapeGridIndex {
  ShapeGridIndex(Map<int, Int32List> cells, Int32List large)
      : this._(cells, large, [_Level(_cellSize, cells, null)], large);

  ShapeGridIndex._(this.cells, this.large, this._levels, this._legacyLarge);

  final Map<int, Int32List> cells;
  final Int32List large;
  final List<_Level> _levels;
  final Int32List _legacyLarge;

  static int cellKey(int cx, int cy) => cx * _keyStride + cy;

  static ShapeGridIndex build(int count, List<double>? Function(int) bboxOf,
      {StorageOrder? order}) {
    final buckets = List.generate(_levelCount, (_) => <int, List<int>>{});
    final canGroup = List.filled(_levelCount, true);
    final large = <int>[];

    for (var position = 0; position < count; position++) {
      final index = order?.indexAt[position] ?? position;
      final bbox = bboxOf(index);
      if (bbox == null) continue;
      var level = 0;
      var size = _cellSize;
      int cellsWide() =>
          ((bbox[2] / size).floor() - (bbox[0] / size).floor() + 1) *
          ((bbox[3] / size).floor() - (bbox[1] / size).floor() + 1);

      if (cellsWide() > _maxFineCells) large.add(index);
      while (level < _levelCount - 1 && cellsWide() > 16) {
        level++;
        size *= 4;
      }
      final cx0 = (bbox[0] / size).floor();
      final cx1 = (bbox[2] / size).floor();
      final cy0 = (bbox[1] / size).floor();
      final cy1 = (bbox[3] / size).floor();
      if (cy0 < 0 || cy1 >= _keyStride) canGroup[level] = false;
      final bucket = buckets[level];
      for (var x = cx0; x <= cx1; x++) {
        for (var y = cy0; y <= cy1; y++) {
          bucket.putIfAbsent(cellKey(x, y), () => []).add(index);
        }
      }
    }

    final levels = <_Level>[];
    var fineCells = <int, Int32List>{};
    for (var level = 0; level < _levelCount; level++) {
      final bucket = buckets[level];
      if (bucket.isEmpty) continue;
      final cells = {
        for (final entry in bucket.entries)
          entry.key: Int32List.fromList(entry.value)
      };
      if (level == 0) fineCells = cells;
      final groups = canGroup[level] ? <int, List<Int32List>>{} : null;
      if (groups != null) {
        for (final entry in cells.entries) {
          final x = (entry.key / _keyStride).floor();
          final y = entry.key % _keyStride;
          final group = cellKey((x / 16).floor(), (y / 16).floor());
          groups.putIfAbsent(group, () => []).add(entry.value);
        }
      }
      levels.add(_Level(_cellSize * (1 << (level * 2)), cells, groups));
    }
    return ShapeGridIndex._(
        fineCells, Int32List.fromList(large), levels, Int32List(0));
  }

  Int32List query(List<double>? Function(int) bboxOf, double minX, double minY,
      double maxX, double maxY,
      {StorageOrder? order}) {
    final candidates = <int>{..._legacyLarge};
    for (final level in _levels) {
      final cx0 = (minX / level.size).floor();
      final cx1 = (maxX / level.size).floor();
      final cy0 = (minY / level.size).floor();
      final cy1 = (maxY / level.size).floor();
      final area = (cx1 - cx0 + 1) * (cy1 - cy0 + 1);
      final groups = level.groups;
      if (area > 16384 && groups != null) {
        final gx0 = (cx0 / 16).floor();
        final gx1 = (cx1 / 16).floor();
        final gy0 = (cy0 / 16).floor();
        final gy1 = (cy1 / 16).floor();
        if ((gx1 - gx0 + 1) * (gy1 - gy0 + 1) <= groups.length) {
          for (var x = gx0; x <= gx1; x++) {
            for (var y = gy0; y <= gy1; y++) {
              final buckets = groups[cellKey(x, y)];
              if (buckets != null) buckets.forEach(candidates.addAll);
            }
          }
          continue;
        }
      }
      if (area > level.cells.length) {
        level.cells.values.forEach(candidates.addAll);
      } else {
        for (var x = cx0; x <= cx1; x++) {
          for (var y = cy0; y <= cy1; y++) {
            final bucket = level.cells[cellKey(x, y)];
            if (bucket != null) candidates.addAll(bucket);
          }
        }
      }
    }

    final reads = candidates.toList();
    if (order == null) {
      reads.sort();
    } else {
      reads.sort((a, b) => order.positionOf[a].compareTo(order.positionOf[b]));
    }
    final matches = <int>[];
    for (final index in reads) {
      final bbox = bboxOf(index);
      if (bbox != null &&
          bbox[0] <= maxX &&
          bbox[2] >= minX &&
          bbox[1] <= maxY &&
          bbox[3] >= minY) {
        matches.add(index);
      }
    }
    if (order != null) matches.sort();
    return Int32List.fromList(matches);
  }
}
