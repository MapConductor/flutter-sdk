import 'dart:async';
import 'dart:typed_data';
import 'remote_image_loader.dart';
import 'tileserver/transparent_tile_png.dart';

/// Encoded image data. Flutter owns decoding and drawing on the canvas.
class RemoteImageDrawable {
  RemoteImageDrawable(this.url) : _bitmap = RemoteImageLoader.cached(url) {
    _settled = _bitmap != null;
    if (!_settled) RemoteImageLoader.load(url, _onLoaded);
  }
  final String url;
  Uint8List? _bitmap;
  bool _settled = false;
  List<void Function()>? _listeners;
  final _loaded = Completer<Uint8List?>();

  /// Completes with the image once the load settles (null on failure).
  Future<Uint8List?> get loaded =>
      _settled ? Future.value(_bitmap) : _loaded.future;
  Uint8List? get bitmap => _bitmap;

  /// Whether the image has arrived.
  bool get isReady => _bitmap != null;

  /// The URL and whether the image has arrived. Changes once, on arrival.
  int identity() => 31 * url.hashCode + (isReady ? 1 : 0);

  /// Calls [listener] once when the load settles (failure included). Returns
  /// false without calling it if the load has already settled.
  bool whenLoaded(void Function() listener) {
    if (_settled) return false;
    (_listeners ??= []).add(listener);
    return true;
  }

  void _onLoaded(Uint8List? result) {
    _bitmap = result;
    _settled = true;
    final toCall = _listeners;
    _listeners = null;
    if (!_loaded.isCompleted) _loaded.complete(result);
    toCall?.forEach((it) => it());
  }
}

class UrlImageDrawable {
  static final _transparent = transparentTilePng;
  UrlImageDrawable(this.url, Uint8List? image) : bitmap = image ?? _transparent;
  final String url;
  final Uint8List bitmap;
  @override
  bool operator ==(Object other) =>
      other is UrlImageDrawable &&
      url == other.url &&
      identical(bitmap, other.bitmap);
  @override
  int get hashCode => 31 * url.hashCode + identityHashCode(bitmap);
}
