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
  GeoRectBounds? _bounds;
  MarkerTileImage? _image;
  int _alpha = 255;
  void update(GroundImageState state, {double? opacity}) {
    final bitmap = decodeImage(state.image);
    _bounds = GeoRectBounds(
        southWest: state.bounds.southWest, northEast: state.bounds.northEast);
    _image = bitmap;
    _alpha = ((opacity ?? state.opacity).clamp(0.0, 1.0) * 255).toInt();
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
    final bytes = _renderTileInternal(request, isCancelled);
    if (isCancelled?.call() == true) return null;
    _cache[key] = bytes;
    _size += _cost(bytes);
    while (_size > cacheSizeKb) {
      _size -= _cost(_cache.remove(_cache.keys.first));
    }
    return bytes;
  }

  Uint8List? _renderTileInternal(
      TileRequest request, bool Function()? cancelled) {
    final sw = _bounds?.southWest, ne = _bounds?.northEast, image = _image;
    if (sw == null || ne == null || image == null) return null;
    final world = tileSize * pow(2.0, request.z).toDouble();
    final left = (sw.longitude + 180) / 360 * world,
        right = (ne.longitude + 180 + (sw.longitude > ne.longitude ? 360 : 0)) /
            360 *
            world;
    final top = mercatorY(ne.latitude) * world,
        bottom = mercatorY(sw.latitude) * world;
    if (right <= left || bottom <= top) return null;
    var x0 = request.x * tileSize.toDouble();
    final y0 = request.y * tileSize.toDouble();
    if (x0 + tileSize <= left || x0 >= right) x0 += world;
    final l = max(left, x0),
        r = min(right, x0 + tileSize),
        t = max(top, y0),
        b = min(bottom, y0 + tileSize);
    if (l >= r || t >= b) return null;
    final sx = ((l - left) / (right - left) * image.width).floor(),
        ex = ((r - left) / (right - left) * image.width).ceil();
    final sy = ((t - top) / (bottom - top) * image.height).floor(),
        ey = ((b - top) / (bottom - top) * image.height).ceil();
    if (sx >= ex || sy >= ey) return null;
    final pixels = Uint8List(tileSize * tileSize * 4);
    for (int y = (t - y0).round(); y < (b - y0).round(); y++) {
      if (cancelled?.call() == true) return null;
      final v = (sy + (y0 + y + .5 - t) * (ey - sy) / (b - t) - .5)
          .clamp(sy.toDouble(), ey - 1.0);
      for (int x = (l - x0).round(); x < (r - x0).round(); x++) {
        final u = (sx + (x0 + x + .5 - l) * (ex - sx) / (r - l) - .5)
            .clamp(sx.toDouble(), ex - 1.0);
        _sample(image, u, v, pixels, 4 * (y * tileSize + x));
      }
    }
    return encodeTilePng(tileSize, tileSize, pixels);
  }

  // Interpolate premultiplied channels so transparent texels cannot bleed.
  void _sample(
      MarkerTileImage image, double u, double v, Uint8List out, int offset) {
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
    out[offset + 3] = (alpha * _alpha / 255).round();
  }
}
