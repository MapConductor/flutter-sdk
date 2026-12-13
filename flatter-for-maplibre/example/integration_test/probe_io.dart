import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

/// Fetches a local tile the way the native map does: over loopback HTTP.
Future<({int status, Uint8List bytes})> fetchLocalTile(String url) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(Uri.parse(url))).close();
    final bytes = await response.expand((chunk) => chunk).toList();
    return (status: response.statusCode, bytes: Uint8List.fromList(bytes));
  } finally {
    client.close();
  }
}

/// A raster server that records the headers of the first request per path.
class HeaderProbe {
  HeaderProbe._(this._server);

  final HttpServer _server;
  final _requests = <String, Completer<Map<String, String?>>>{};

  static Future<HeaderProbe> start() async {
    final probe = HeaderProbe._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    probe._server.listen((request) async {
      final received = probe._requests[request.uri.pathSegments.first];
      if (received != null && !received.isCompleted) {
        received.complete({
          'user-agent': request.headers.value('user-agent'),
          'x-map-test': request.headers.value('x-map-test'),
        });
      }
      request.response.headers.contentType = ContentType('image', 'png');
      request.response.add(transparentTilePng);
      await request.response.close();
    });
    return probe;
  }

  String template(String path) =>
      'http://127.0.0.1:${_server.port}/$path/{z}/{x}/{y}.png';

  Future<Map<String, String?>> expect(String path) =>
      (_requests[path] = Completer()).future;

  Future<void> close() => _server.close(force: true);
}
