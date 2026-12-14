import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show MethodChannel;

import 'platform_common.dart';

/// Whether files written with [writeFile] outlive the app session.
const bool persistentStorage = true;

final _client = HttpClient()
  ..connectionTimeout = const Duration(seconds: 15)
  ..userAgent =
      'MapConductorExamples/1.0 (https://github.com/MapConductor/android-sdk)';
final _rawClient = HttpClient()
  ..autoUncompress = false
  ..connectionTimeout = const Duration(seconds: 10);

/// GET (or POST with [body]) [url]. With [raw] the body comes as sent, with
/// no automatic decompression (PMTiles ranges and glyphs).
Future<FetchResult> fetchBytes(
  String url, {
  Map<String, String> headers = const {},
  List<int>? body,
  bool raw = false,
  Duration timeout = const Duration(seconds: 30),
}) async {
  final client = raw ? _rawClient : _client;
  final request = body == null
      ? await client.getUrl(Uri.parse(url))
      : await client.postUrl(Uri.parse(url));
  headers.forEach(request.headers.set);
  if (body != null) {
    request.headers.contentType = ContentType.json;
    request.add(body);
  }
  final response = await request.close().timeout(timeout);
  final out = BytesBuilder(copy: false);
  await response.timeout(timeout).forEach(out.add);
  final names = <String, String>{};
  response.headers.forEach((name, values) => names[name] = values.join(','));
  return FetchResult(response.statusCode, out.takeBytes(), names);
}

/// gzip, as stored in PMTiles directories and MVT tiles.
List<int> gunzip(List<int> bytes) => gzip.decode(bytes);
List<int> gzipBytes(List<int> bytes) => gzip.encode(bytes);

File _file(String name) => File('${Directory.systemTemp.path}/$name');

Future<Uint8List?> readFile(String name) async {
  final file = _file(name);
  return await file.exists() ? file.readAsBytes() : null;
}

Future<bool> fileExists(String name) => _file(name).exists();

/// Writes through a `.part` file and renames, so a reader never sees half.
Future<void> writeFile(String name, List<int> bytes) async {
  final file = _file(name);
  await file.parent.create(recursive: true);
  final temp = File('${file.path}.part');
  await temp.writeAsBytes(bytes, flush: true);
  await temp.rename(file.path);
}

Future<void> deleteFile(String name) async {
  final file = _file(name);
  if (await file.exists()) await file.delete();
}

/// Deletes the directory [name] and everything below it.
Future<void> deleteDirectory(String name) async {
  final dir = Directory('${Directory.systemTemp.path}/$name');
  if (await dir.exists()) await dir.delete(recursive: true);
}

Future<bool> directoryExists(String name) =>
    Directory('${Directory.systemTemp.path}/$name').exists();

/// A loopback HTTP server that hands each GET's path to a handler.
class LocalEndpoint {
  LocalEndpoint._(this._server);
  final HttpServer _server;

  static Future<LocalEndpoint> start(EndpointHandler handler) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      try {
        final reply = await handler(request.uri.pathSegments);
        response.statusCode = reply.status;
        if (reply.contentType != null) {
          response.headers.contentType = ContentType.parse(reply.contentType!);
        }
        if (reply.body != null) response.add(reply.body!);
      } catch (_) {
        response.statusCode = 502;
      } finally {
        try {
          await response.close();
        } catch (_) {}
      }
    });
    return LocalEndpoint._(server);
  }

  String get baseUrl => 'http://127.0.0.1:${_server.port}';

  Future<void> close() => _server.close(force: true);
}

/// A raster tile server that reports the `X-Map-Test` header of each request
/// it receives, for the raster-header page.
class HeaderEcho {
  HeaderEcho._(this._server);
  final HttpServer _server;

  static Future<HeaderEcho> start(
    Uint8List tile,
    void Function(String? value) onHeader,
  ) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      onHeader(r.headers.value('X-Map-Test'));
      r.response.headers.contentType = ContentType('image', 'png');
      r.response.add(tile);
      await r.response.close();
    });
    return HeaderEcho._(server);
  }

  String get template => 'http://127.0.0.1:${_server.port}/{z}/{x}/{y}.png';

  Future<void> close() => _server.close(force: true);
}

/// Hands a `google.navigation:` URI to the native side (Android intent / iOS
/// Maps), as the Android example does.
Future<void> openDirections(String navigationUri) =>
    const MethodChannel('com.mapconductor.examples/directions')
        .invokeMethod<void>('open', navigationUri);

void logError(String message) => stderr.writeln(message);

/// Android and iOS read the Google Maps key natively; nothing to load.
Future<void> loadGoogleMapsScript(String apiKey) async {}
