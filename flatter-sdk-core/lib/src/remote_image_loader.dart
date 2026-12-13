import 'dart:async';
import 'dart:typed_data';

import 'remote_image_loader_stub.dart'
    if (dart.library.io) 'remote_image_loader_io.dart' as platform;

typedef RemoteImageFetch = FutureOr<Uint8List?> Function(Uri uri);

abstract final class RemoteImageLoader {
  static final _pending = <String, Future<Uint8List?>>{};

  // Dart retains encoded bytes, not platform bitmap objects.
  static const _maxCacheBytes = 32 * 1024 * 1024;
  static final _cache = <String, Uint8List>{};
  static int _size = 0;
  static Uint8List? cached(String url) {
    final hit = _cache.remove(url);
    if (hit != null) _cache[url] = hit;
    return hit;
  }

  static Future<Uint8List?> load(String url) async {
    final hit = cached(url);
    if (hit != null) return hit;
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    return _pending.putIfAbsent(url, () async {
      try {
        final bytes = uri.scheme == 'data'
            ? uri.data?.contentAsBytes()
            : await platform.fetchImage(uri);
        if (bytes == null || bytes.isEmpty) return null;
        if (bytes.length <= _maxCacheBytes && uri.scheme != 'data') {
          _cache[url] = bytes;
          _size += bytes.length;
          while (_size > _maxCacheBytes) {
            _size -= _cache.remove(_cache.keys.first)!.length;
          }
        }
        return bytes;
      } on Exception {
        return null;
      } finally {
        // Keep a synchronous data URI completion behind putIfAbsent.
        scheduleMicrotask(() => _pending.remove(url));
      }
    });
  }
}
