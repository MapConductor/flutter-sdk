import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

/// android-sdk の `AdaptiveInterpolation`。
abstract final class AdaptiveInterpolation {
  static const EARTH_CIRCUMFERENCE_METERS = Earth.CIRCUMFERENCE_METERS;
  static const TILE_SIZE_PIXELS = 256.0;

  /// Target segment length on screen (pixels).
  ///
  /// 400px roughly preserves the historical "1000m at zoom16 near the
  /// equator" behavior: zoom16 meters/px ≈ 2.39 → 2.39 * 400 ≈ 956m.
  static const TARGET_SEGMENT_PIXELS = 400.0;

  static const MIN_SEGMENT_LENGTH_METERS = 50.0;
  static const MAX_SEGMENT_LENGTH_METERS = 100000.0;

  static double maxSegmentLengthMeters({
    required double zoom,
    required double latitude,
  }) {
    final metersPerPixel =
        (EARTH_CIRCUMFERENCE_METERS *
            math.cos(latitude.abs() * math.pi / 180)) /
        (TILE_SIZE_PIXELS * math.pow(2.0, zoom));
    return (metersPerPixel * TARGET_SEGMENT_PIXELS).clamp(
      MIN_SEGMENT_LENGTH_METERS,
      MAX_SEGMENT_LENGTH_METERS,
    );
  }

  /// 64-bit FNV-1a over quantized lat/lng to avoid floating instability.
  /// Dart's int wraps like Kotlin's Long on native platforms; on the web the
  /// value differs but stays a stable key within the app.
  static int pointsHash(List<GeoPointInterface> points) {
    var hash = _fnvOffsetBasis;
    const prime = 0x100000001b3;
    for (final point in points) {
      final lat = (point.latitude * 1e6).round();
      final lng = (point.longitude * 1e6).round();
      hash = (hash ^ lat) * prime;
      hash = (hash ^ lng) * prime;
    }
    hash = (hash ^ points.length) * prime;
    return hash;
  }

  // -0x340d631b7bdddcdb: not a web-representable literal.
  static final _fnvOffsetBasis = int.parse('-3750763034362895579');

  static String cacheKey(int pointsHash, double maxSegmentLengthMeters) =>
      '${pointsHash}_${maxSegmentLengthMeters.round()}';
}

/// android-sdk の `LatLngInterpolationCache`（`LruCache` の代わりに挿入順の
/// Map で最近使った順を保つ）。
class LatLngInterpolationCache {
  LatLngInterpolationCache({required this.maxEntries});

  final int maxEntries;
  final _cache = <String, List<gm.LatLng>>{};

  List<gm.LatLng>? get(String key) {
    final hit = _cache.remove(key);
    if (hit != null) _cache[key] = hit;
    return hit;
  }

  void put(String key, List<gm.LatLng> value) {
    _cache.remove(key);
    _cache[key] = value;
    while (_cache.length > maxEntries) {
      _cache.remove(_cache.keys.first);
    }
  }
}
