import 'dart:typed_data';
import 'remote_image_loader.dart';
import 'tileserver/transparent_tile_png.dart';

/// Encoded image data. Flutter owns decoding and drawing on the canvas.
class RemoteImageDrawable {
  RemoteImageDrawable(this.url) : _bitmap = RemoteImageLoader.cached(url) {
    if (_bitmap != null) {
      _listeners = null;
      loaded = Future.value(_bitmap);
    } else {
      loaded = RemoteImageLoader.load(url).then(_onLoaded);
    }
  }
  final String url;
  late final Future<Uint8List?> loaded;
  Uint8List? _bitmap;
  Uint8List? get bitmap => _bitmap;
  bool get isReady => _bitmap != null;
  int identity() => 31 * url.hashCode + (isReady ? 1 : 0);
  List<void Function()>? _listeners = [];
  bool whenLoaded(void Function() listener) {
    if (_listeners == null) return false;
    _listeners!.add(listener);
    return true;
  }

  Uint8List? _onLoaded(Uint8List? result) {
    _bitmap = result;
    final listeners = _listeners!;
    _listeners = null;
    for (final listener in listeners) {
      listener();
    }
    return result;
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
