import '../internal_map_conductor_api.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import '../shapetile/tile_activity.dart';
import '../tileserver/tile_provider_interface.dart';
import '../tileserver/tile_request.dart';
import 'gl_shape_scene.dart';
import 'gl_shape_rasterizer.dart';
import 'shape_grid_index.dart';
import 'shape_tile_storage.dart';

typedef ShapeSceneRasterizer = FutureOr<Uint8List?> Function(
    GlShapeScene scene, bool Function() isCancelled);

abstract class ShapeTilePainter<T extends Object, S extends Object> {
  bool get thinSubpixelOverlaps => false;
  List<double> bbox(T item);
  double strokeWidth(T item);
  bool isVisible(T item);
  S simplify(T item, double scale);
  /// Pixel slot, -1 outside the tile, or -2 when the shape is not subpixel.
  int subpixelSlot(
          T item, double scale, double originX, double originY, int tileSize) =>
      -2;
  bool record(GlShapeScene scene, T item, S shape, double originX,
      double originY, double r);
}

class ShapeTileRenderCancelled implements Exception {
  const ShapeTileRenderCancelled();
}

typedef _TileKey = (int, int, int, int);

@InternalMapConductorApi()
class ShapeTileRenderer<T extends Object, S extends Object>
    extends TileProviderInterface {
  ShapeTileRenderer({
    required this.painter,
    required this.rasterize,
    this.tileSize = 256,
    this.cacheSizeBytes = DEFAULT_CACHE_BYTES,
  });

  static const DEFAULT_CACHE_BYTES = 16 * 1024 * 1024;
  final int tileSize;
  final int cacheSizeBytes;
  final ShapeTilePainter<T, S> painter;
  final ShapeSceneRasterizer rasterize;
  final activity = TileActivity();

  ShapeTileStorage<T>? _storage;
  ShapeGridIndex? _index;
  Uint8List? _active;

  void forEachItem(List<int> indices, void Function() checkCancelled,
      void Function(int, T?) action) {
    final storage = _storage;
    if (storage == null) {
      for (var i = 0; i < indices.length; i++) {
        action(i, null);
      }
      return;
    }
    storage.retain();
    try {
      storage.forEachItem(indices, checkCancelled, action);
    } finally {
      storage.release();
    }
  }

  T? itemAt(int index) => _storage?[index];

  void setActiveItems(Uint8List active) {
    if (_storage == null) return;
    _active = Uint8List.fromList(active);
    _generation++;
    _cache.clear();
    _cacheBytes = 0;
  }

  void clear() {
    _storage?.release();
    _storage = null;
    _active = null;
    _index = null;
    _simplifications.clear();
    _generation++;
    _cache.clear();
    _cacheBytes = 0;
  }

  double get maxStroke => _storage?.maxStroke ?? 0;
  Int32List candidates(double minX, double minY, double maxX, double maxY) {
    final storage = _storage;
    if (storage == null) return Int32List(0);
    final mask = _active;
    return _index?.query(
            (i) => mask != null && (i >= mask.length || mask[i] == 0)
                ? null
                : storage.bbox(i),
            minX,
            minY,
            maxX,
            maxY,
            order: storage.storageOrder) ??
        Int32List(0);
  }

  int _generation = 0;
  final _cache = <_TileKey, Uint8List>{};
  int _cacheBytes = 0;
  final _simplifications = <int, Map<int, S>>{};

  void replace(List<T?> items) => setItems(items);
  void setItems(List<T?> items) {
    setStorage(MemoryShapeTileStorage<T>(items, painter));
  }

  void setStorage(ShapeTileStorage<T> storage,
      {void Function() checkCancelled = _neverCancelled}) {
    _install(storage, checkCancelled);
    _active = null;
    _cache.clear();
    _cacheBytes = 0;
  }

  void update(List<(int, T?)> updates) {
    if (updates.isEmpty) return;
    final previous = _storage;
    if (previous == null) return;
    final next = previous.updated(updates);
    final dirty = <List<double>>[];
    final priorStroke = maxStroke;
    try {
      for (final (i, _) in updates) {
        if (i < 0 || i >= previous.size) continue;
        final before = previous.bbox(i), after = next.bbox(i);
        if (before != null) dirty.add(before);
        if (after != null) dirty.add(after);
      }
    } catch (_) {
      next.release();
      rethrow;
    }
    _install(next, _neverCancelled);
    final pad = math.max(priorStroke, maxStroke) / 2 + 1;
    for (final key in _cache.keys.toList()) {
      final (z, x, y, _) = key;
      final scale = tileSize * math.pow(2, z);
      final cell = [
        (x * tileSize - pad) / scale,
        (y * tileSize - pad) / scale,
        ((x + 1) * tileSize + pad) / scale,
        ((y + 1) * tileSize + pad) / scale,
      ];
      if (dirty.any((box) =>
          box[0] <= cell[2] &&
          box[2] >= cell[0] &&
          box[1] <= cell[3] &&
          box[3] >= cell[1])) {
        _cacheBytes -= _cache.remove(key)!.length;
      }
    }
  }

  void _install(ShapeTileStorage<T> storage, void Function() checkCancelled) {
    late final ShapeGridIndex index;
    try {
      var built = 0;
      index = ShapeGridIndex.build(storage.size, (i) {
        if (built++ % 4096 == 0) checkCancelled();
        return storage.bbox(i);
      }, order: storage.storageOrder);
      checkCancelled();
    } catch (_) {
      storage.release();
      rethrow;
    }
    final previous = _storage;
    _storage = storage;
    _index = index;
    previous?.release();
    _generation++;
    _simplifications.clear();
  }

  _TileKey? _keyOf(TileRequest request) {
    if (request.z < 0 || request.z > 26) return null;
    final n = 1 << request.z;
    if (request.y < 0 || request.y >= n) return null;
    return (
      request.z,
      request.x % n,
      request.y,
      request.pixelRatio.clamp(1, 3)
    );
  }

  GlShapeScene? buildScene(TileRequest request,
      {bool Function()? isCancelled}) {
    final key = _keyOf(request);
    final index = _index;
    if (key == null || index == null) return null;
    final (z, x, y, ratio) = key;
    final scale = tileSize * (1 << z).toDouble();
    final originX = x * tileSize.toDouble();
    final originY = y * tileSize.toDouble();
    final storage = _storage!;
    final pad = storage.maxStroke / 2 + 1;
    final hits = candidates((originX - pad) / scale, (originY - pad) / scale,
        (originX + tileSize + pad) / scale, (originY + tileSize + pad) / scale);

    var scene = GlShapeScene(tileSize * ratio,
        orderedCircles: painter.thinSubpixelOverlaps);
    final perZoom = _simplifications.remove(z) ?? <int, S>{};
    _simplifications[z] = perZoom;
    if (_simplifications.length > 4)
      _simplifications.remove(_simplifications.keys.first);

    void checkCancelled() {
      if (isCancelled?.call() ?? false) throw const ShapeTileRenderCancelled();
    }

    void record(int i, T item) {
      final shape = perZoom.putIfAbsent(i, () => painter.simplify(item, scale));
      painter.record(scene, item, shape, originX, originY, ratio.toDouble());
    }

    // File-backed storage visits blocks by location, not z-index.
    // Retain only visible winners and replay in the original draw order.
    final lastDot = <int, int>{};
    final deferred = List<T?>.filled(hits.length, null);
    storage.forEachItem(hits, checkCancelled, (k, item) {
      if (item == null || !painter.isVisible(item)) return;
      final slot =
          painter.subpixelSlot(item, scale, originX, originY, tileSize);
      if (slot != -2) {
        if (slot < 0) return;
        final prior = lastDot[slot];
        if (prior != null) {
          if (prior > k) return;
          deferred[prior] = null;
        }
        lastDot[slot] = k;
      }
      deferred[k] = item;
    });
    void recordAll() {
      for (final (k, item) in deferred.indexed) {
        if (k % 4096 == 0) checkCancelled();
        if (item != null) record(hits[k], item);
      }
    }

    try {
      recordAll();
    } on NeedsBatches {
      scene = GlShapeScene(tileSize * ratio);
      recordAll();
    }
    return scene.isEmpty ? null : scene.finish();
  }

  /// Uncompressed RGBA pixels in row order, or null for an empty tile.
  Uint8List? renderBitmap(int x, int y, int z, {int pixelRatio = 1}) {
    final scene =
        buildScene(TileRequest(x: x, y: y, z: z, pixelRatio: pixelRatio));
    return scene == null
        ? null
        : GlShapeRasterizer.renderRgba(scene, () => false);
  }

  @override
  Future<Uint8List?> renderTile(TileRequest request,
          {bool Function()? isCancelled}) =>
      activity.during(() async {
        final key = _keyOf(request);
        if (key == null) return null;
        bool cancelled() => isCancelled?.call() ?? false;
        if (cancelled()) throw const ShapeTileRenderCancelled();
        final cached = _cache.remove(key);
        if (cached != null) {
          _cache[key] = cached;
          return Uint8List.fromList(cached);
        }
        final generation = _generation;
        final scene = buildScene(request, isCancelled: cancelled);
        if (scene == null) return null;
        final bytes = await rasterize(scene, cancelled);
        if (cancelled()) throw const ShapeTileRenderCancelled();
        if (bytes != null &&
            _generation == generation &&
            bytes.length <= cacheSizeBytes) {
          final prior = _cache.remove(key);
          if (prior != null) _cacheBytes -= prior.length;
          _cache[key] = Uint8List.fromList(bytes);
          _cacheBytes += bytes.length;
          while (_cacheBytes > cacheSizeBytes) {
            _cacheBytes -= _cache.remove(_cache.keys.first)!.length;
          }
        }
        return bytes;
      });
}

void _neverCancelled() {}
