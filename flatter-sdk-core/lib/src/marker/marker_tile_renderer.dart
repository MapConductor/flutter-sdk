import 'dart:math' as math;
import 'dart:typed_data';

import '../projection/web_mercator.dart' show WEB_MERCATOR_MAX_LATITUDE;
import '../shapetile/shape_grid_index.dart';
import '../tileserver/tile_png_encoder.dart';
import '../tileserver/tile_provider_interface.dart';
import '../tileserver/tile_request.dart';
import 'marker.dart';
import 'marker_icon.dart';
import 'marker_manager.dart';
import 'marker_tile_image.dart';
import 'marker_tile_label.dart';
import 'marker_tiling_options.dart';

class PointD {
  const PointD({required this.x, required this.y});
  final double x, y;
  @override
  bool operator ==(Object other) =>
      other is PointD && x == other.x && y == other.y;
  @override
  int get hashCode => Object.hash(x, y);
}

class MarkerTileRenderer<ActualMarker> extends TileProviderInterface {
  MarkerTileRenderer({
    required this.markerManager,
    required this.defaultIcon,
    this.options = MarkerTilingOptions.Default,
    this.tileSize = 256,
    this.displayTileZoom,
    this.extraIconScale = 1,
    this.decodeImage = MarkerTileImage.decodePng,
  }) {
    RangeError.checkValueInInterval(tileSize, 1, 1024, 'tileSize');
  }

  final MarkerManager<ActualMarker> markerManager;
  final MarkerIconInterface defaultIcon;
  final MarkerTilingOptions options;
  final int tileSize;
  final int? displayTileZoom;
  final double extraIconScale;
  final MarkerTileImage? Function(Uint8List) decodeImage;

  final _models = <(int, int), _TileModel>{};
  final _tiles = <(int, int, int, int), Uint8List>{};
  int _cacheBytes = 0;
  int _revision = -1;

  void clear() => invalidate();

  void invalidate() {
    _models.clear();
    _tiles.clear();
    _cacheBytes = 0;
    _revision = markerManager.revision;
  }

  @override
  Uint8List? renderTile(TileRequest request, {bool Function()? isCancelled}) {
    if (isCancelled?.call() ?? false) return null;
    final TileRequest(:x, :y, :z, :pixelRatio) = request;
    if (z < 0 || z > 30 || pixelRatio < 1 || pixelRatio > 4) return null;
    final columns = 1 << z;
    if (y < 0 || y >= columns) return null;
    if (_revision != markerManager.revision) invalidate();
    final tileX = x % columns;
    final key = (tileX, y, z, pixelRatio);
    final cached = _tiles.remove(key);
    if (cached != null) {
      _tiles[key] = cached;
      return Uint8List.fromList(cached);
    }

    final modelKey = (z, pixelRatio);
    final model = _models.remove(modelKey) ?? _build(z, pixelRatio);
    _models[modelKey] = model;
    if (_models.length > 3) _models.remove(_models.keys.first);
    if (model.markers.isEmpty && !options.debugTileOverlay) return null;

    final size = tileSize * pixelRatio;
    final left = tileX * size;
    final top = y * size;
    final world = size * columns;
    final padding = model.padding;
    final minX = (left - padding) / world;
    final maxX = (left + size + padding) / world;
    final minY = math.max(0.0, (top - padding) / world);
    final maxY = math.min(1.0, (top + size + padding) / world);
    final placements = <(int, int)>[];
    for (var shift = minX.floor(); shift <= maxX.floor(); shift++) {
      final indices = model.index.query(
        model.boundsOf,
        math.max(0, minX - shift),
        minY,
        math.min(1, maxX - shift),
        maxY,
      );
      placements.addAll(indices.map((index) => (index, shift)));
    }
    if (placements.isEmpty && !options.debugTileOverlay) return null;
    placements.sort((a, b) {
      final order = a.$1.compareTo(b.$1);
      return order == 0 ? a.$2.compareTo(b.$2) : order;
    });
    final rgba = Uint8List(size * size * 4);
    var painted = options.debugTileOverlay;
    if (painted) {
      for (var i = 0; i < size; i++) {
        for (final pixel in [i, i * size]) {
          rgba[pixel * 4] = 255;
          rgba[pixel * 4 + 3] = 255;
        }
      }
    }

    final draws = [
      for (final (index, shift) in placements)
        (
          marker: model.markers[index],
          x: (model.markers[index].x + shift) * world - left,
          y: model.markers[index].y * world - top
        )
    ];
    final groups =
        <(int, int, int, int), ({MarkerTileImage? image, int last})>{};
    (int, int, int, int) bounds(int i) {
      final (:marker, :x, :y) = draws[i];
      final body = marker.body;
      return (
        (x + body.x + 0.5).floor(),
        (y + body.y + 0.5).floor(),
        body.width,
        body.height
      );
    }

    if (options.declutterPx <= 0) {
      for (var i = 0; i < draws.length; i++) {
        final marker = draws[i].marker;
        final rectangle = bounds(i);
        final previous = groups[rectangle];
        final image = marker.body.image;
        final mixed = marker.label != null ||
            (previous != null && !identical(previous.image, image));
        groups[rectangle] = (image: mixed ? null : image, last: i);
      }
    }
    for (final labels in [false, true]) {
      for (var i = 0; i < draws.length; i++) {
        if (isCancelled?.call() ?? false) return null;
        if (!labels && groups.isNotEmpty) {
          final group = groups[bounds(i)]!;
          if (group.image != null && group.last != i) continue;
        }
        final (:marker, :x, :y) = draws[i];
        final sprite = labels ? marker.label : marker.body;
        if (sprite != null) painted = sprite.paint(rgba, size, x, y) || painted;
      }
    }
    if (!painted) return null;
    final bytes = encodeTilePng(size, size, rgba);
    if (bytes.length <= options.cacheSize) {
      _tiles[key] = Uint8List.fromList(bytes);
      _cacheBytes += bytes.length;
      while (_cacheBytes > options.cacheSize) {
        _cacheBytes -= _tiles.remove(_tiles.keys.first)!.length;
      }
    }
    return bytes;
  }

  PointD _geoToTilePoint(double longitude, double latitude, int zoom) {
    final n = (1 << zoom).toDouble();
    final wrapped = ((longitude + 180) % 360 + 360) % 360 - 180;
    final x = ((wrapped + 180) / 360 * n) % n;
    final lat =
        latitude.clamp(-WEB_MERCATOR_MAX_LATITUDE, WEB_MERCATOR_MAX_LATITUDE) *
            math.pi /
            180;
    final y =
        (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n;
    return PointD(x: x, y: y.clamp(0.0, n - 1e-9));
  }

  _TileModel _build(int zoom, int ratio) {
    final world = tileSize * ratio * (1 << zoom);
    final zoomScale = math.pow(2, zoom - (displayTileZoom ?? zoom)).toDouble();
    final scale = zoomScale * ratio;
    final cellSize = options.declutterPx * scale;
    final icons =
        Map<MarkerIconInterface, (BitmapIcon, MarkerTileLabel?)>.identity();
    final decoded = Map<BitmapIcon, MarkerTileImage?>.identity();
    final sprites = <(BitmapIcon, double, double, double), _Sprite?>{};
    final placements = <_Placement>[];

    _Sprite? makeSprite(
        BitmapIcon bitmap, double scale, double offsetX, double offsetY) {
      return sprites.putIfAbsent((bitmap, scale, offsetX, offsetY), () {
        final width = bitmap.size.width * scale;
        final height = bitmap.size.height * scale;
        final x = offsetX * scale - bitmap.anchor.dx * width;
        final y = offsetY * scale - bitmap.anchor.dy * height;
        if (![width, height, x, y]
                .every((value) => value.isFinite && value.abs() <= 16384) ||
            width <= 0 ||
            height <= 0) return null;
        final image =
            decoded.putIfAbsent(bitmap, () => decodeImage(bitmap.bitmap));
        if (image == null) return null;
        return _Sprite(image, math.max(1, width.round()),
            math.max(1, height.round()), x, y);
      });
    }

    for (final entity in markerManager.allEntities()) {
      if (!entity.tiling || !entity.visible) continue;
      final state = entity.state;
      final position = state.position;
      if (!position.longitude.isFinite || !position.latitude.isFinite) continue;
      final iconScale = scale *
          extraIconScale *
          (options.iconScaleCallback?.call(state, displayTileZoom ?? zoom) ??
              1);
      if (!iconScale.isFinite || iconScale <= 0) continue;
      final icon = state.icon ?? defaultIcon;
      final (bitmap, label) = icons.putIfAbsent(icon, () {
        if (icon is MarkerTileIconParts) {
          final parts = icon.tileParts();
          return (parts.body, parts.label);
        }
        return (icon.toBitmapIcon(), null);
      });
      final body = makeSprite(bitmap, iconScale, 0, 0);
      if (body == null) continue;
      final labelSprite = label == null
          ? null
          : makeSprite(label.bitmap, iconScale, label.centerOffsetX,
              label.centerOffsetY);
      final point =
          _geoToTilePoint(position.longitude, position.latitude, zoom);
      final x = point.x / (1 << zoom), y = point.y / (1 << zoom);
      placements.add(_Placement(
          x, y, state.zIndex ?? 0, placements.length, body, labelSprite));
    }
    placements.sort(_Placement.compare);
    if (cellSize.isFinite && cellSize > 0) {
      final cells = <(int, int), _Placement>{};
      for (final marker in placements) {
        final cell = (
          (marker.x * world / cellSize).floor(),
          (marker.y * world / cellSize).floor()
        );
        final previous = cells[cell];
        if (previous == null || marker.winsAgainst(previous)) {
          cells[cell] = marker;
        }
      }
      placements
        ..clear()
        ..addAll(cells.values)
        ..sort(_Placement.compare);
    }
    return _TileModel(placements, scale * extraIconScale);
  }
}

class _TileModel {
  _TileModel(this.markers, this.scale);
  final double scale;
  final List<_Placement> markers;
  late final double padding = markers.fold(
      1.0 + LabelledIconExtent.maxPx * scale,
      (max, marker) => math.max(
          max, 1.0 + math.max(marker.body.reach, marker.label?.reach ?? 0)));
  late final index = ShapeGridIndex.build(markers.length, boundsOf);
  List<double> boundsOf(int i) => markers[i].bounds;
}

class _Placement {
  _Placement(this.x, this.y, this.z, this.sequence, this.body, this.label);
  final double x, y;
  final int z, sequence;
  final _Sprite body;
  final _Sprite? label;
  late final bounds = [x, y, x, y];

  static int compare(_Placement a, _Placement b) {
    final z = a.z.compareTo(b.z);
    return z == 0 ? _byPosition(a, b) : z;
  }

  static int _byPosition(_Placement a, _Placement b) {
    final y = a.y.compareTo(b.y);
    if (y != 0) return y;
    final x = b.x.compareTo(a.x);
    return x == 0 ? a.sequence.compareTo(b.sequence) : x;
  }

  bool winsAgainst(_Placement other) {
    if (label == null && other.label == null) return true;
    if (label == null) return false;
    if (other.label == null) return true;
    final south = y.compareTo(other.y);
    return south == 0 ? x >= other.x : south > 0;
  }
}

class _Sprite {
  const _Sprite(this.image, this.width, this.height, this.x, this.y);
  final MarkerTileImage image;
  final int width, height;
  final double x, y;

  double get reach => math.max(math.max(x.abs(), y.abs()),
      math.max((x + width).abs(), (y + height).abs()));

  bool paint(Uint8List tile, int size, double anchorX, double anchorY) {
    final left = (anchorX + x + 0.5).floor();
    final top = (anchorY + y + 0.5).floor();
    final endX = math.min(size, left + width);
    final endY = math.min(size, top + height);
    var painted = false;
    for (var ty = math.max(0, top); ty < endY; ty++) {
      final sy = ((ty - top) * 2 + 1) * image.height ~/ (2 * height);
      for (var tx = math.max(0, left); tx < endX; tx++) {
        final sx = ((tx - left) * 2 + 1) * image.width ~/ (2 * width);
        final source = (sy * image.width + sx) * 4;
        final target = (ty * size + tx) * 4;
        final alpha = image.rgba[source + 3];
        if (alpha == 0) continue;
        final remaining = tile[target + 3] * (255 - alpha);
        final weight = alpha * 255 + remaining;
        for (var channel = 0; channel < 3; channel++) {
          tile[target + channel] = (image.rgba[source + channel] * alpha * 255 +
                  tile[target + channel] * remaining +
                  weight ~/ 2) ~/
              weight;
        }
        tile[target + 3] = (weight + 127) ~/ 255;
        painted = true;
      }
    }
    return painted;
  }
}
