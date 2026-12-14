import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:archive/archive.dart' show GZipDecoder, GZipEncoder;
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:web/web.dart' as web;

import 'platform_common.dart';

/// The browser gives a page no file system: saved packages and archives live
/// in memory for the session (a reload forgets them).
const bool persistentStorage = false;

/// Browser fetch. Subject to CORS; `User-Agent` and `Accept-Encoding` are
/// set by the browser and dropped here, and the browser always undoes
/// `Content-Encoding`, so [raw] changes nothing.
Future<FetchResult> fetchBytes(
  String url, {
  Map<String, String> headers = const {},
  List<int>? body,
  bool raw = false,
  Duration timeout = const Duration(seconds: 30),
}) async {
  final requestHeaders = web.Headers();
  headers.forEach((name, value) {
    final lower = name.toLowerCase();
    if (lower == 'accept-encoding' || lower == 'user-agent') return;
    requestHeaders.set(name, value);
  });
  final controller = web.AbortController();
  final timer = Timer(timeout, () => controller.abort());
  try {
    if (body != null) requestHeaders.set('content-type', 'application/json');
    final response = await web.window
        .fetch(
          url.toJS,
          web.RequestInit(
            method: body == null ? 'GET' : 'POST',
            headers: requestHeaders,
            body: body == null ? null : Uint8List.fromList(body).toJS,
            signal: controller.signal,
          ),
        )
        .toDart;
    final buffer = await response.arrayBuffer().toDart;
    final names = <String, String>{};
    for (final name in const ['content-range', 'content-type']) {
      final value = response.headers.get(name);
      if (value != null) names[name] = value;
    }
    return FetchResult(response.status, buffer.toDart.asUint8List(), names);
  } finally {
    timer.cancel();
  }
}

List<int> gunzip(List<int> bytes) => const GZipDecoder().decodeBytes(bytes);
List<int> gzipBytes(List<int> bytes) => const GZipEncoder().encodeBytes(bytes);

final _files = <String, Uint8List>{};

Future<Uint8List?> readFile(String name) async => _files[name];

Future<bool> fileExists(String name) async => _files.containsKey(name);

Future<void> writeFile(String name, List<int> bytes) async =>
    _files[name] = Uint8List.fromList(bytes);

Future<void> deleteFile(String name) async => _files.remove(name);

Future<void> deleteDirectory(String name) async =>
    _files.removeWhere((key, _) => key.startsWith('$name/'));

Future<bool> directoryExists(String name) async =>
    _files.keys.any((key) => key.startsWith('$name/'));

var _nextEndpoint = 0;

/// A route on the SDK's `LocalTileServer`: maplibre-gl-js requests
/// `mc-local-tile://…/files/<route>/<path>` and the server answers from the
/// handler in-process. A file route carries no status, so 204 becomes an
/// empty 200 (an empty vector tile) and any other non-200 a 404.
class LocalEndpoint {
  LocalEndpoint._(this._server, this._route);
  final LocalTileServer _server;
  final String _route;

  static Future<LocalEndpoint> start(EndpointHandler handler) async {
    final server = await TileServerRegistry.get();
    final route = 'example-endpoint-${++_nextEndpoint}';
    server.registerFiles(
      route,
      '',
      fallback: (relative) async {
        try {
          final reply = await handler(relative.split('/'));
          return switch (reply.status) {
            200 => reply.body ?? Uint8List(0),
            204 => Uint8List(0),
            _ => null,
          };
        } catch (_) {
          return null;
        }
      },
    );
    return LocalEndpoint._(server, route);
  }

  String get baseUrl => _server.filesUrl(_route);

  Future<void> close() async => _server.unregisterFiles(_route);
}

/// The raster-header page's tile server. A page cannot listen on a socket,
/// so this stands in for `window.fetch` on one made-up host and reports the
/// headers the SDK's `mc-headers+` protocol sends there; every other request
/// goes to the real fetch. (A real server sees the same headers, provided it
/// allows them in its CORS preflight.)
class HeaderEcho {
  HeaderEcho._(this._host, this._tile, this._onHeader);

  static var _next = 0;
  static JSFunction? _original;
  static final _echoes = <String, HeaderEcho>{};

  final String _host;
  final Uint8List _tile;
  final void Function(String?) _onHeader;

  static Future<HeaderEcho> start(
    Uint8List tile,
    void Function(String? value) onHeader,
  ) async {
    final echo = HeaderEcho._(
      'header-echo-${++_next}.mapconductor.invalid',
      tile,
      onHeader,
    );
    _echoes[echo._host] = echo;
    if (_original == null) {
      final original = _original = globalContext['fetch'] as JSFunction;
      globalContext['fetch'] = ((JSAny input, JSAny? init) {
        final url = input.isA<JSString>()
            ? (input as JSString).toDart
            : (input as web.Request).url;
        final target = _echoes[Uri.tryParse(url)?.host];
        if (target == null) {
          return original.callAsFunction(web.window, input, init);
        }
        final headers = init == null
            ? null
            : (init as web.RequestInit).headers as web.Headers?;
        target._onHeader(headers?.get('X-Map-Test'));
        return Future<JSAny?>.value(
          web.Response(
            target._tile.toJS,
            web.ResponseInit(
              status: 200,
              headers: {'content-type': 'image/png'}.jsify() as JSObject,
            ),
          ),
        ).toJS;
      }).toJS;
    }
    return echo;
  }

  String get template => 'http://$_host/{z}/{x}/{y}.png';

  Future<void> close() async {
    _echoes.remove(_host);
    if (_echoes.isEmpty && _original != null) {
      globalContext['fetch'] = _original;
      _original = null;
    }
  }
}

/// No intent on the web: the same destination in Google Maps, in a new tab.
Future<void> openDirections(String navigationUri) async {
  final query = navigationUri.replaceFirst('google.navigation:q=', '');
  web.window.open(
    'https://www.google.com/maps/dir/?api=1&destination=$query',
    '_blank',
  );
}

void logError(String message) => debugPrint(message);

/// Loads the Maps JavaScript API that google_maps_flutter_web expects on the
/// page, once.
Future<void> loadGoogleMapsScript(String apiKey) async {
  if (web.document.querySelector('script[data-google-maps]') != null) return;
  final done = Completer<void>();
  final script = web.HTMLScriptElement()
    ..src =
        'https://maps.googleapis.com/maps/api/js?key=${Uri.encodeQueryComponent(apiKey)}&loading=async&libraries=marker'
    ..async = true
    ..setAttribute('data-google-maps', '');
  script.onload = ((web.Event _) => done.complete()).toJS;
  script.onerror = ((web.Event _) {
    debugPrint('Google Maps JavaScript API failed to load');
    done.complete();
  }).toJS;
  web.document.head!.append(script);
  await done.future;
}
