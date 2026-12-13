import 'dart:async';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'remote_image_loader_stub.dart'
    if (dart.library.io) 'remote_image_loader_io.dart'
    if (dart.library.js_interop) 'remote_image_loader_web.dart' as platform;

typedef RemoteImageFetch = FutureOr<Uint8List?> Function(String url);

/// Reads images named by URL (`ImageIcon.imageUrl`, `GroundImageState`'s
/// `imageUrl`).
///
/// - A URL is fetched at most once at a time; every waiter gets the same
///   bytes.
/// - Loaded images are remembered up to [_maxCacheBytes] in total.
/// - A URL that failed stays failed for the life of the app and later
///   requests get null at once. The failure is logged once per URL.
/// - Supports http / https / file / data.
///
/// Dart retains encoded bytes, not platform bitmap objects.
abstract final class RemoteImageLoader {
  static const _tag = 'MapConductor';
  static const _maxCacheBytes = 32 * 1024 * 1024;

  /// Fetches the bytes of a URL. Replaced in tests.
  static RemoteImageFetch fetch = _defaultFetch;

  static final _cache = <String, Uint8List>{};
  static int _size = 0;
  static final _waiting = <String, List<void Function(Uint8List?)>>{};
  static final _failed = <String>{};

  /// The loaded and remembered image, or null (does not start a load).
  static Uint8List? cached(String url) {
    final hit = _cache.remove(url);
    if (hit != null) _cache[url] = hit;
    return hit;
  }

  /// Loads the image at [url] and calls [onDone] once when done (null on
  /// failure).
  ///
  /// A remembered image or a URL that already failed calls it at once.
  static void load(String url, void Function(Uint8List?) onDone) {
    final Uint8List? settled;
    final hit = cached(url);
    if (hit != null) {
      settled = hit;
    } else if (_failed.contains(url)) {
      settled = null;
    } else {
      final listeners = _waiting[url];
      if (listeners != null) {
        listeners.add(onDone);
      } else {
        _waiting[url] = [onDone];
        _start(url);
      }
      return;
    }
    onDone(settled);
  }

  static void _start(String url) {
    scheduleMicrotask(() async {
      Uint8List? bytes;
      Object? error;
      try {
        bytes = await fetch(url);
        if (bytes == null || bytes.isEmpty) {
          throw ArgumentError('not an image');
        }
      } catch (e) {
        bytes = null;
        error = e;
      }
      if (bytes != null) {
        _put(url, bytes);
      } else if (_failed.add(url)) {
        developer.log('Failed to load image: $url',
            name: _tag, level: 900, error: error);
      }
      final listeners = _waiting.remove(url) ?? const [];
      for (final listener in listeners) {
        listener(bytes);
      }
    });
  }

  static void _put(String url, Uint8List bytes) {
    if (bytes.length > _maxCacheBytes) return;
    final previous = _cache.remove(url);
    if (previous != null) _size -= previous.length;
    _cache[url] = bytes;
    _size += bytes.length;
    while (_size > _maxCacheBytes) {
      _size -= _cache.remove(_cache.keys.first)!.length;
    }
  }

  /// Forgets remembered images and failures and restores the fetcher. For
  /// tests.
  static void resetForTest() {
    _cache.clear();
    _size = 0;
    _failed.clear();
    fetch = _defaultFetch;
  }

  static FutureOr<Uint8List?> _defaultFetch(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) throw ArgumentError('Unsupported image URL: $url');
    if (uri.scheme == 'data') return uri.data?.contentAsBytes();
    return platform.fetchImage(uri);
  }
}
