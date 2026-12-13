import 'dart:async';
import 'dart:typed_data';

import '../internal_map_conductor_api.dart';
import 'local_tile_server_transport_stub.dart'
    if (dart.library.io) 'local_tile_server_transport_io.dart'
    if (dart.library.js_interop) 'local_tile_server_transport_web.dart'
    as transport;
import 'tile_provider_interface.dart';
import 'tile_request.dart';
import 'transparent_tile_png.dart';

typedef TileCoordinate = ({int y, int pixelRatio});
final _tileFileName = RegExp(r'^([0-9]+)(?:@([0-9]+)x)?\.png$');

TileCoordinate? parseTileCoordinate(String fileName) {
  final match = _tileFileName.firstMatch(fileName);
  final y = match == null ? null : _parseInt32(match.group(1)!);
  if (y == null) return null;
  final ratio = int.tryParse(match!.group(2) ?? '1');
  return ratio == null || ratio < 1 || ratio > 3
      ? null
      : (y: y, pixelRatio: ratio);
}

int? _parseInt32(String value) {
  final number = int.tryParse(value, radix: 10);
  return number == null || number < -2147483648 || number > 2147483647
      ? null
      : number;
}

typedef _Response = LocalTileResponse;

/// What the server answers for one URL: the HTTP status, body and headers it
/// would send over loopback HTTP. 200 carries a body (a transparent tile for
/// an empty spot), 404 is a URL no route knows, 503 is a render that failed or
/// was cancelled, which the map must retry rather than cache.
@InternalMapConductorApi()
typedef LocalTileResponse = ({
  int status,
  Uint8List? bytes,
  String? contentType,
  String cacheControl
});
typedef _Document = ({String contentType, Uint8List body});
typedef _FileRoute = ({
  String directory,
  FutureOr<Uint8List?> Function(String relativePath)? fallback,
});

class LocalTileServer {
  LocalTileServer._(this._transport, this._forceNoStoreCache);

  static const _longCache = 'public, max-age=31536000, immutable';
  static const _noStore = 'no-store, no-cache, must-revalidate, max-age=0';

  final transport.LocalTileServerTransport _transport;
  final _providers = <String, TileProviderInterface>{};
  final _levelGates = <String, bool Function(int)>{};
  final _documents = <String, _Document>{};
  final _files = <String, _FileRoute>{};
  final _preparing = _PermitPool(32);
  final _rendering = _PermitPool(2);
  bool _forceNoStoreCache;

  static Future<LocalTileServer> startServer(
      {bool forceNoStoreCache = false}) async {
    final binding = await transport.LocalTileServerTransport.bind();
    final server = LocalTileServer._(binding, forceNoStoreCache);
    server.start();
    return server;
  }

  bool _started = false;

  /// Starts accepting requests. A stopped server cannot be restarted.
  void start() {
    if (_started) return;
    _started = true;
    _transport.listen(_resolve);
  }

  String get baseUrl => _transport.baseUrl;

  /// The URL scheme of [baseUrl] when requests are answered in-process rather
  /// than over loopback HTTP (Flutter web: `mc-local-tile`), else null. A map
  /// library on that platform routes the scheme to [resolveInProcess].
  @InternalMapConductorApi()
  static String? get inProcessScheme => transport.inProcessScheme;

  /// Answers a URL handed out by any running server of this isolate without
  /// HTTP, with the same routing and outcomes as the loopback server. Null
  /// when no running server owns [url] or the platform serves over HTTP.
  /// [isCancelled] plays the part of a dropped connection.
  @InternalMapConductorApi()
  static Future<LocalTileResponse?> resolveInProcess(String url,
      {bool Function() isCancelled = _notCancelled}) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != inProcessScheme) {
      return Future.value(null);
    }
    return transport.resolveInProcess(uri, isCancelled);
  }
  bool isRunning() => _transport.isRunning;
  void setForceNoStoreCache(bool value) => _forceNoStoreCache = value;

  Future<void> stop() async {
    final stopping = _transport.close();
    _preparing.close();
    _rendering.close();
    await stopping;
  }

  void register(String routeId, TileProviderInterface provider) =>
      _providers[routeId] = provider;

  void unregister(String routeId) {
    _providers.remove(routeId);
    _levelGates.remove(routeId);
  }

  void setLevelGate(String routeId, bool Function(int)? gate) {
    if (gate == null) {
      _levelGates.remove(routeId);
    } else {
      _levelGates[routeId] = gate;
    }
  }

  void registerDocument(String id, String contentType, Uint8List body) =>
      _documents[id] =
          (contentType: contentType, body: Uint8List.fromList(body));
  void unregisterDocument(String id) => _documents.remove(id);
  String documentUrl(String id) => '$baseUrl/docs/$id';

  void registerFiles(
    String routeId,
    String directory, {
    FutureOr<Uint8List?> Function(String relativePath)? fallback,
  }) =>
      _files[routeId] = (directory: directory, fallback: fallback);

  void unregisterFiles(String routeId) => _files.remove(routeId);
  String filesUrl(String routeId) => '$baseUrl/files/$routeId';

  String urlTemplate(String routeId, int tileSize, {String? cacheKey}) {
    final version = cacheKey == null ? '' : '/$cacheKey';
    return '$baseUrl/tiles/$routeId/$tileSize$version/{z}/{x}/{y}.png';
  }

  String urlTemplateWithQueryCacheKey(
          String routeId, int tileSize, String cacheKey) =>
      '${urlTemplate(routeId, tileSize)}?v=${Uri.encodeQueryComponent(cacheKey)}';

  Future<Uint8List?> renderLocalTile(String url,
      {bool Function() isCancelled = _notCancelled}) async {
    if (!url.startsWith('$baseUrl/')) return null;
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final result = await _resolveTile(
        uri.pathSegments, isCancelled);
    return result.bytes;
  }

  static _Response _missing() =>
      (status: 404, bytes: null, contentType: null, cacheControl: _noStore);
  static _Response _failed() =>
      (status: 503, bytes: null, contentType: null, cacheControl: _noStore);
  static _Response _ok(Uint8List body, String type, String cache) =>
      (status: 200, bytes: body, contentType: type, cacheControl: cache);

  Future<_Response> _resolve(Uri uri, bool Function() isCancelled) async {
    final segments = uri.pathSegments;
    if (segments.isEmpty) return _missing();
    if (segments.first == 'docs' && segments.length == 2) {
      final document = _documents[segments[1]];
      return document == null
          ? _missing()
          : _ok(document.body, document.contentType, _noStore);
    }
    if (segments.first == 'files' && segments.length >= 3) {
      final route = _files[segments[1]];
      final relative = segments.skip(2).toList();
      if (route == null ||
          relative.any((segment) =>
              segment.isEmpty ||
              segment == '.' ||
              segment == '..' ||
              segment.contains('/') ||
              segment.contains(r'\') ||
              segment.contains('\x00'))) {
        return _missing();
      }
      final type = _contentType(relative.last);
      final file = await transport.readRouteFile(route.directory, relative);
      if (file != null)
        return _ok(file, type, _forceNoStoreCache ? _noStore : _longCache);
      final fallback = await route.fallback?.call(relative.join('/'));
      return fallback == null ? _missing() : _ok(fallback, type, _noStore);
    }
    return _resolveTile(segments, isCancelled);
  }

  Future<_Response> _resolveTile(
      List<String> parts, bool Function() isCancelled) async {
    if ((parts.length != 6 && parts.length != 7) || parts.first != 'tiles')
      return _missing();
    final provider = _providers[parts[1]];
    final size = _parseInt32(parts[2]);
    final z = _parseInt32(parts[parts.length - 3]);
    final x = _parseInt32(parts[parts.length - 2]);
    final coordinate = parseTileCoordinate(parts.last);
    if (provider == null ||
        size == null ||
        size <= 0 ||
        size > 2048 ||
        z == null ||
        x == null ||
        coordinate == null) return _missing();

    bool cancelled() => !isRunning() || isCancelled();
    if (cancelled()) return _failed();
    final pixelSize = size * coordinate.pixelRatio;
    if (_levelGates[parts[1]]?.call(z) ?? false) {
      return _ok(TransparentTilePng.bytes(pixelSize), 'image/png', _noStore);
    }
    final cache = _forceNoStoreCache ? _noStore : _longCache;
    final request = TileRequest(
        x: x, y: coordinate.y, z: z, pixelRatio: coordinate.pixelRatio);
    if (!await _preparing.acquire(cancelled)) return _failed();
    try {
      await provider.prepareTile(request, isCancelled: cancelled);
    } on Exception {
      // Android attempts the render even when preparation fails.
    } finally {
      _preparing.release();
    }
    if (!await _rendering.acquire(cancelled)) return _failed();
    Uint8List? rendered;
    try {
      rendered = await provider.renderTile(request, isCancelled: cancelled);
    } catch (_) {
      return _failed();
    } finally {
      _rendering.release();
    }
    if (cancelled()) return _failed();
    return _ok(
        rendered ?? TransparentTilePng.bytes(pixelSize), 'image/png', cache);
  }

  static String _contentType(String filename) {
    return switch (filename.split('.').last.toLowerCase()) {
      'mvt' || 'pbf' => 'application/x-protobuf',
      'json' => 'application/json',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      _ => 'application/octet-stream',
    };
  }
}

class _PermitPool {
  _PermitPool(this._available);

  int _available;
  bool _closed = false;
  final _pending = <({Completer<bool> completer, bool Function() cancelled})>[];

  Future<bool> acquire(bool Function() cancelled) async {
    if (_closed || cancelled()) return false;
    if (_available > 0) {
      _available--;
      return true;
    }
    if (_pending.length >= 256) return false;
    final completer = Completer<bool>();
    final entry = (completer: completer, cancelled: cancelled);
    _pending.add(entry);
    final timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (cancelled() && _pending.remove(entry)) completer.complete(false);
    });
    try {
      return await completer.future;
    } finally {
      timer.cancel();
    }
  }

  void release() {
    while (_pending.isNotEmpty) {
      final entry = _pending.removeAt(0);
      if (entry.cancelled()) {
        entry.completer.complete(false);
      } else {
        entry.completer.complete(true);
        return;
      }
    }
    _available++;
  }

  void close() {
    _closed = true;
    for (final entry in _pending) {
      entry.completer.complete(false);
    }
    _pending.clear();
  }
}

bool _notCancelled() => false;
