import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:web/web.dart' as web;

/// Fetches a local tile the way maplibre-gl-js does on the web: resolved
/// in-process through the `mc-local-tile` scheme.
Future<({int status, Uint8List bytes})> fetchLocalTile(String url) async {
  final response = await LocalTileServer.resolveInProcess(url);
  return (
    status: response?.status ?? 404,
    bytes: response?.bytes ?? Uint8List(0),
  );
}

/// A page cannot listen on a socket, so the "server" is a stand-in for
/// `window.fetch` that answers one made-up host and records the headers the
/// `mc-headers+` protocol sends. Every other URL goes to the real fetch.
class HeaderProbe {
  HeaderProbe._(this._host);

  static var _next = 0;
  static JSFunction? _original;
  static final _probes = <String, HeaderProbe>{};

  final String _host;
  final _requests = <String, Completer<Map<String, String?>>>{};

  static Future<HeaderProbe> start() async {
    final probe = HeaderProbe._('probe${++_next}.mapconductor.invalid');
    _probes[probe._host] = probe;
    if (_original == null) {
      final original = _original = globalContext['fetch'] as JSFunction;
      globalContext['fetch'] = ((JSAny input, JSAny? init) {
        final url = input.isA<JSString>()
            ? (input as JSString).toDart
            : (input as web.Request).url;
        final uri = Uri.tryParse(url);
        final target = uri == null ? null : _probes[uri.host];
        if (target == null) {
          return original.callAsFunction(web.window, input, init)
              as JSPromise<web.Response>;
        }
        final headers = init == null
            ? web.Headers()
            : ((init as web.RequestInit).headers as web.Headers? ??
                  web.Headers());
        final received = target._requests[uri!.pathSegments.first];
        if (received != null && !received.isCompleted) {
          received.complete({
            'user-agent': headers.get('user-agent'),
            'x-map-test': headers.get('x-map-test'),
          });
        }
        return Future.value(
          web.Response(
            transparentTilePng.toJS,
            web.ResponseInit(
              status: 200,
              headers: {'content-type': 'image/png'}.jsify() as JSObject,
            ),
          ),
        ).toJS;
      }).toJS;
    }
    return probe;
  }

  String template(String path) => 'http://$_host/$path/{z}/{x}/{y}.png';

  Future<Map<String, String?>> expect(String path) =>
      (_requests[path] = Completer()).future;

  Future<void> close() async {
    _probes.remove(_host);
    if (_probes.isEmpty && _original != null) {
      globalContext['fetch'] = _original;
      _original = null;
    }
  }
}
