import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:web/web.dart' as web;

/// Prefix put in front of `https://` / `http://` for a raster source whose
/// host has `extraHeaders`. maplibre-gl-js only takes request headers through
/// `transformRequest`, which it reads once when the map is created and
/// maplibre_gl's web plugin does not expose, so those requests go through a
/// protocol that fetches with the headers instead.
const _headerPrefix = 'mc-headers+';

bool _registered = false;

/// Registers the MapConductor protocols on maplibre-gl-js (once per page
/// load; the registration is global, so it covers every map and survives
/// style reloads).
///
/// - `mc-local-tile://`: tiles of every [LocalTileServer], answered in-process
///   (react-sdk's `registerMapLibreTileProtocol`).
/// - `mc-headers+https://`, `mc-headers+http://`: raster requests that need
///   `RasterLayerState.extraHeaders`.
///
/// Call it before adding any source that uses those schemes: maplibre looks
/// the protocol up when the request is made.
void ensureMapLibreWebProtocols() {
  if (_registered) return;
  final maplibre = globalContext['maplibregl'];
  if (maplibre == null || !maplibre.isA<JSObject>()) {
    throw StateError('maplibre-gl-js is not loaded');
  }
  final api = maplibre as JSObject;
  if (!api.has('addProtocol')) {
    throw StateError('maplibre-gl-js has no addProtocol');
  }
  final local = LocalTileServer.inProcessScheme;
  if (local != null) {
    api.callMethod<JSAny?>('addProtocol'.toJS, local.toJS, _loadLocal.toJS);
  }
  for (final scheme in const ['https', 'http']) {
    api.callMethod<JSAny?>(
      'addProtocol'.toJS,
      '$_headerPrefix$scheme'.toJS,
      _loadWithHeaders.toJS,
    );
  }
  _registered = true;
}

/// [url] routed through the header protocol when its host has
/// `extraHeaders` (registered by `MapLibreRasterHeaderInjector`), else as is.
String mapLibreWebRasterUrl(String url) {
  if (!url.startsWith('https://') && !url.startsWith('http://')) return url;
  final rule = RasterHeaderRuleSet.shared.headersFor(url.split('{').first);
  if (rule == null || rule.extraHeaders.isEmpty) return url;
  return '$_headerPrefix$url';
}

JSPromise<JSObject> _loadLocal(JSObject params, web.AbortController abort) =>
    _local(params, abort).toJS;

JSPromise<JSObject> _loadWithHeaders(
  JSObject params,
  web.AbortController abort,
) => _withHeaders(params, abort).toJS;

Future<JSObject> _local(JSObject params, web.AbortController abort) async {
  final url = (params['url'] as JSString).toDart;
  final response = await LocalTileServer.resolveInProcess(
    url,
    isCancelled: () => abort.signal.aborted,
  );
  final bytes = response?.bytes;
  // A failed or cancelled render throws, which maplibre reads as a load to
  // retry; answering it with a transparent tile would cache a hole. 404 is a
  // URL no route knows, an error as over HTTP.
  if (response == null || response.status != 200 || bytes == null) {
    throw _jsError('${response?.status ?? 404} $url');
  }
  return _result(params, bytes, cacheControl: response.cacheControl);
}

Future<JSObject> _withHeaders(
  JSObject params,
  web.AbortController abort,
) async {
  final url = (params['url'] as JSString).toDart.substring(
    _headerPrefix.length,
  );
  final headers = web.Headers();
  final rule = RasterHeaderRuleSet.shared.headersFor(url);
  rule?.extraHeaders.forEach((name, value) => headers.set(name, value));
  final response = await web.window
      .fetch(url.toJS, web.RequestInit(headers: headers, signal: abort.signal))
      .toDart;
  if (!response.ok) throw _jsError('${response.status} $url');
  final buffer = await response.arrayBuffer().toDart;
  var bytes = buffer.toDart.asUint8List();
  if (_type(params) == 'json') {
    // A TileJSON names its tile URLs; send those with the headers too.
    final json = jsonDecode(utf8.decode(bytes));
    if (json is Map<String, dynamic> && json['tiles'] is List) {
      json['tiles'] = [
        for (final tile in json['tiles'] as List)
          tile is String ? mapLibreWebRasterUrl(tile) : tile,
      ];
      bytes = utf8.encode(jsonEncode(json));
    }
  }
  return _result(
    params,
    bytes,
    cacheControl: response.headers.get('cache-control'),
    expires: response.headers.get('expires'),
  );
}

String? _type(JSObject params) => (params['type'] as JSString?)?.toDart;

/// maplibre's `GetResourceResponse`: `data` as the request's `type` expects
/// (parsed JSON, a string, or an ArrayBuffer of encoded bytes for tiles and
/// images), plus the expiry headers it caches by.
JSObject _result(
  JSObject params,
  Uint8List bytes, {
  String? cacheControl,
  String? expires,
}) {
  final JSAny data = switch (_type(params)) {
    'json' => (globalContext['JSON'] as JSObject).callMethod<JSAny>(
      'parse'.toJS,
      utf8.decode(bytes).toJS,
    ),
    'string' => utf8.decode(bytes).toJS,
    _ => _arrayBuffer(bytes),
  };
  final result = JSObject()..['data'] = data;
  if (cacheControl != null) result['cacheControl'] = cacheControl.toJS;
  if (expires != null) result['expires'] = expires.toJS;
  return result;
}

JSArrayBuffer _arrayBuffer(Uint8List bytes) {
  final whole =
      bytes.offsetInBytes == 0 &&
      bytes.lengthInBytes == bytes.buffer.lengthInBytes;
  return (whole ? bytes : Uint8List.fromList(bytes)).buffer.toJS;
}

JSObject _jsError(String message) => (globalContext['Error'] as JSFunction)
    .callAsConstructor<JSObject>(message.toJS);
