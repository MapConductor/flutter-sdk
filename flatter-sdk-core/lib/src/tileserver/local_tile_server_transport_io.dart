import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

typedef _Response = ({
  int status,
  Uint8List? bytes,
  String? contentType,
  String cacheControl
});

/// Loopback HTTP needs no custom scheme.
const String? inProcessScheme = null;

class LocalTileServerTransport {
  LocalTileServerTransport._(this._server);

  final HttpServer _server;
  bool isRunning = true;

  static Future<LocalTileServerTransport> bind() async =>
      LocalTileServerTransport._(
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  String get baseUrl => 'http://127.0.0.1:${_server.port}';

  void listen(Future<_Response> Function(Uri, bool Function()) resolve) {
    _server.listen((request) async {
      final response = request.response;
      var disconnected = false;
      unawaited(response.done.then<void>((_) {}, onError: (Object _) {
        disconnected = true;
      }));
      try {
        if (request.method != 'GET' && request.method != 'HEAD') {
          response.statusCode = 405;
          response.headers.set(HttpHeaders.allowHeader, 'GET, HEAD');
          return;
        }
        final result =
            await resolve(request.uri, () => disconnected || !isRunning);
        response.statusCode = result.status;
        if (result.status == 503)
          response.headers.set(HttpHeaders.retryAfterHeader, '1');
        response.headers
            .set(HttpHeaders.cacheControlHeader, result.cacheControl);
        if (result.contentType != null) {
          response.headers
              .set(HttpHeaders.contentTypeHeader, result.contentType!);
        }
        final bytes = result.bytes;
        response.contentLength = bytes?.length ?? 0;
        if (bytes != null && request.method != 'HEAD') response.add(bytes);
      } catch (_) {
        if (!disconnected) response.statusCode = 503;
      } finally {
        try {
          await response.close();
        } catch (_) {
          // The map can abandon requests while moving or zooming.
        }
      }
    });
  }

  Future<void> close() async {
    isRunning = false;
    await _server.close(force: true);
  }
}

Future<Uint8List?> readRouteFile(String root, List<String> relative) async {
  try {
    final directory = Directory(root);
    final canonicalRoot = await directory.resolveSymbolicLinks();
    final file = File.fromUri(
        directory.absolute.uri.resolveUri(Uri(pathSegments: relative)));
    final canonicalFile = await file.resolveSymbolicLinks();
    final prefix = canonicalRoot.endsWith(Platform.pathSeparator)
        ? canonicalRoot
        : canonicalRoot + Platform.pathSeparator;
    if (!canonicalFile.startsWith(prefix)) return null;
    return await File(canonicalFile).readAsBytes();
  } on FileSystemException {
    return null;
  }
}

/// Requests arrive over HTTP; nothing resolves in-process.
Future<_Response?> resolveInProcess(Uri uri, bool Function() isCancelled) =>
    Future.value(null);
