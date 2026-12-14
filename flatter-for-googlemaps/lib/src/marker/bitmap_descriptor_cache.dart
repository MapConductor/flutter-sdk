import 'dart:collection';
import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

/// Cache wrapper for BitmapDescriptor to avoid recreating instances for
/// identical bitmaps. Uses the bitmap's identity as the cache key, as
/// android-sdk uses `bitmap.hashCode()`.
abstract final class BitmapDescriptorCache {
  // Bounded LRU (count-based, max 512 entries) rather than an unbounded map:
  // this is a process-global singleton whose clearCache() is never called.
  static const _maxEntries = 512;
  static final _cache =
      LinkedHashMap<BitmapIcon, gm.BitmapDescriptor>.identity();

  /// Gets a cached BitmapDescriptor for the given bitmap, or creates and
  /// caches a new one. The descriptor shows the bitmap at its logical size
  /// ([BitmapIcon.size]); the PNG's own width gives the pixel ratio.
  static gm.BitmapDescriptor fromBitmap(BitmapIcon bitmap) {
    final hit = _cache.remove(bitmap);
    if (hit != null) {
      _cache[bitmap] = hit;
      return hit;
    }
    final descriptor = gm.BytesMapBitmap(
      bitmap.bitmap,
      imagePixelRatio: _pixelRatio(bitmap),
    );
    _cache[bitmap] = descriptor;
    while (_cache.length > _maxEntries) {
      _cache.remove(_cache.keys.first);
    }
    return descriptor;
  }

  static double _pixelRatio(BitmapIcon icon) {
    final bytes = icon.bitmap;
    if (bytes.length < 24 || icon.size.width <= 0) return 1;
    final width = ByteData.sublistView(bytes).getUint32(16);
    return width <= 0 ? 1 : width / icon.size.width;
  }

  /// Clears the entire cache.
  static void clearCache() => _cache.clear();

  /// Gets the current cache size for debugging/monitoring purposes.
  static int getCacheSize() => _cache.length;
}
