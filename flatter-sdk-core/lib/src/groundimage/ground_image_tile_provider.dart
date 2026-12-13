import 'dart:math';
import 'dart:typed_data';

import '../features/geo_rect_bounds.dart';
import '../marker/marker_tile_image.dart';
import '../polygon/polygon_tile_geometry.dart' show mercatorY;
import '../tileserver/tile_png_encoder.dart';
import '../tileserver/tile_provider_interface.dart';
import '../tileserver/tile_request.dart';
import 'ground_image.dart';

/// Raster fallback for drivers without native ground images. The default
/// decoder accepts PNG. Drivers may inject a platform decoder for other formats.
class GroundImageTileProvider extends TileProviderInterface {
  static const DEFAULT_TILE_SIZE = 512;
  GroundImageTileProvider(
      {this.tileSize = DEFAULT_TILE_SIZE,
      this.cacheSizeKb = 8192,
      this.decodeImage = MarkerTileImage.decodePng}) {
    if (tileSize <= 0 || cacheSizeKb < 0)
      throw ArgumentError('Invalid tile or cache size');
  }
  final int tileSize, cacheSizeKb;
  final MarkerTileImage? Function(Uint8List) decodeImage;
  final _cache = <(int, int, int), Uint8List?>{};
  int _size = 0;
  _Overlay? _overlay;

  void update(GroundImageState state, {double? opacity}) {
    final snapshotBounds = GeoRectBounds(
        southWest: state.bounds.southWest, northEast: state.bounds.northEast);
    final bitmap = decodeImage(state.image);
    _overlay = bitmap == null
        ? null
        : _Overlay(
            bounds: snapshotBounds,
            bitmap: bitmap,
            opacity: (opacity ?? state.opacity).clamp(0.0, 1.0),
          );
    _cache.clear();
    _size = 0;
  }

  int _cost(Uint8List? data) => max(1, (data?.length ?? 0) ~/ 1024);
  @override
  Uint8List? renderTile(TileRequest request, {bool Function()? isCancelled}) {
    if (isCancelled?.call() == true) return null;
    final key = (request.z, request.x, request.y);
    if (_cache.containsKey(key)) {
      final bytes = _cache.remove(key);
      _cache[key] = bytes;
      return bytes;
    }
    final overlaySnapshot = _overlay;
    final bytes = overlaySnapshot == null || overlaySnapshot.bounds.isEmpty
        ? null
        : _renderTileInternal(overlaySnapshot, request);
    if (isCancelled?.call() == true) return null;
    _cache[key] = bytes;
    _size += _cost(bytes);
    while (_size > cacheSizeKb) {
      _size -= _cost(_cache.remove(_cache.keys.first));
    }
    return bytes;
  }

  Uint8List? _renderTileInternal(_Overlay overlay, TileRequest request) {
    final sw = overlay.bounds.southWest;
    final ne = overlay.bounds.northEast;
    if (sw == null || ne == null) return null;

    final worldSize = tileSize * pow(2.0, request.z).toDouble();

    final north = ne.latitude;
    final south = sw.latitude;
    final west = sw.longitude;
    var east = ne.longitude;
    if (west > east) east += 360.0;

    final overlayLeft = _WebMercator.lonToPixelX(west, worldSize);
    final overlayRight = _WebMercator.lonToPixelX(east, worldSize);
    final overlayTop = _WebMercator.latToPixelY(north, worldSize);
    final overlayBottom = _WebMercator.latToPixelY(south, worldSize);

    final overlayWidth = overlayRight - overlayLeft;
    final overlayHeight = overlayBottom - overlayTop;
    if (overlayWidth <= 0.0 || overlayHeight <= 0.0) return null;

    final tileLeftBase = request.x * tileSize.toDouble();
    final tileRightBase = tileLeftBase + tileSize;
    final tileTop = request.y * tileSize.toDouble();
    final tileBottom = tileTop + tileSize;

    final double tileLeft;
    if (_rectsIntersect(
        overlayLeft, overlayRight, tileLeftBase, tileRightBase)) {
      tileLeft = tileLeftBase;
    } else if (_rectsIntersect(overlayLeft, overlayRight,
        tileLeftBase + worldSize, tileRightBase + worldSize)) {
      tileLeft = tileLeftBase + worldSize;
    } else {
      return null;
    }
    final tileRight = tileLeft + tileSize;

    final interLeft = max(overlayLeft, tileLeft);
    final interRight = min(overlayRight, tileRight);
    final interTop = max(overlayTop, tileTop);
    final interBottom = min(overlayBottom, tileBottom);
    if (interLeft >= interRight || interTop >= interBottom) return null;

    final bitmap = overlay.bitmap;
    final srcLeft = ((interLeft - overlayLeft) / overlayWidth * bitmap.width)
        .floor()
        .clamp(0, bitmap.width);
    final srcRight = ((interRight - overlayLeft) / overlayWidth * bitmap.width)
        .ceil()
        .clamp(0, bitmap.width);
    final srcTop = ((interTop - overlayTop) / overlayHeight * bitmap.height)
        .floor()
        .clamp(0, bitmap.height);
    final srcBottom =
        ((interBottom - overlayTop) / overlayHeight * bitmap.height)
            .ceil()
            .clamp(0, bitmap.height);
    if (srcLeft >= srcRight || srcTop >= srcBottom) return null;

    final alpha = (overlay.opacity * 255.0).toInt().clamp(0, 255);
    final pixels = Uint8List(tileSize * tileSize * 4);
    for (int y = (interTop - tileTop).round();
        y < (interBottom - tileTop).round();
        y++) {
      final v = (srcTop +
              (tileTop + y + .5 - interTop) *
                  (srcBottom - srcTop) /
                  (interBottom - interTop) -
              .5)
          .clamp(srcTop.toDouble(), srcBottom - 1.0);
      for (int x = (interLeft - tileLeft).round();
          x < (interRight - tileLeft).round();
          x++) {
        final u = (srcLeft +
                (tileLeft + x + .5 - interLeft) *
                    (srcRight - srcLeft) /
                    (interRight - interLeft) -
                .5)
            .clamp(srcLeft.toDouble(), srcRight - 1.0);
        _sample(bitmap, u, v, pixels, 4 * (y * tileSize + x), alpha);
      }
    }
    return encodeTilePng(tileSize, tileSize, pixels);
  }

  bool _rectsIntersect(
          double aLeft, double aRight, double bLeft, double bRight) =>
      aLeft < bRight && aRight > bLeft;

  // Interpolate premultiplied channels so transparent texels cannot bleed.
  void _sample(MarkerTileImage image, double u, double v, Uint8List out,
      int offset, int opacity) {
    final x = u.floor(), y = v.floor(), dx = u - x, dy = v - y;
    double alpha = 0, r = 0, g = 0, b = 0;
    for (int j = 0; j < 2; j++) {
      for (int i = 0; i < 2; i++) {
        final index = 4 *
            (min<int>(y + j, image.height - 1) * image.width +
                min<int>(x + i, image.width - 1));
        final weight = (i == 0 ? 1 - dx : dx) *
            (j == 0 ? 1 - dy : dy) *
            image.rgba[index + 3];
        alpha += weight;
        r += image.rgba[index] * weight;
        g += image.rgba[index + 1] * weight;
        b += image.rgba[index + 2] * weight;
      }
    }
    if (alpha == 0) return;
    out[offset] = (r / alpha).round();
    out[offset + 1] = (g / alpha).round();
    out[offset + 2] = (b / alpha).round();
    out[offset + 3] = (alpha * opacity / 255).round();
  }
}

class _Overlay {
  const _Overlay(
      {required this.bounds, required this.bitmap, required this.opacity});
  final GeoRectBounds bounds;
  final MarkerTileImage bitmap;
  final double opacity;
}

abstract final class _WebMercator {
  static double lonToPixelX(double lon, double worldSize) =>
      (lon + 180.0) / 360.0 * worldSize;

  static double latToPixelY(double lat, double worldSize) =>
      mercatorY(lat) * worldSize;
}
