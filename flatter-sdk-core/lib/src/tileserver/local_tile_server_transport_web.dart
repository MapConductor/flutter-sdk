import 'dart:async';
import 'dart:typed_data';

typedef _Response = ({
  int status,
  Uint8List? bytes,
  String? contentType,
  String cacheControl
});
typedef _Resolver = Future<_Response> Function(Uri, bool Function());

/// The URL scheme web servers hand out. A browser page cannot listen on a
/// socket, so the server answers in-process: the map library is given URLs
/// under this scheme and routes them to [resolveInProcess] (MapLibre:
/// `maplibregl.addProtocol`). Same scheme as react-sdk's `mc-local-tile`.
const String? inProcessScheme = 'mc-local-tile';

/// One "bound" server. Each gets its own host part (`mc-local-tile://s1`), so
/// several maps with their own servers stay apart as they do on 127.0.0.1
/// with different ports.
class LocalTileServerTransport {
  LocalTileServerTransport._(this._host);

  static var _nextId = 0;
  static final _bound = <String, LocalTileServerTransport>{};

  final String _host;
  _Resolver? _resolve;
  bool isRunning = true;

  static Future<LocalTileServerTransport> bind() async {
    final transport = LocalTileServerTransport._('s${++_nextId}');
    _bound[transport._host] = transport;
    return transport;
  }

  String get baseUrl => '$inProcessScheme://$_host';

  void listen(_Resolver resolve) => _resolve = resolve;

  Future<void> close() async {
    isRunning = false;
    _bound.remove(_host);
  }
}

/// Answers [uri] from the server it names. Null when no running server owns
/// the host (a stopped server, or a URL from an earlier page load).
Future<_Response?> resolveInProcess(Uri uri, bool Function() isCancelled) {
  final transport = LocalTileServerTransport._bound[uri.host];
  final resolve = transport?._resolve;
  if (transport == null || resolve == null || !transport.isRunning) {
    return Future.value(null);
  }
  return resolve(uri, () => isCancelled() || !transport.isRunning);
}

/// There is no file system: file routes answer from their fallback only.
Future<Uint8List?> readRouteFile(String root, List<String> relative) async =>
    null;
