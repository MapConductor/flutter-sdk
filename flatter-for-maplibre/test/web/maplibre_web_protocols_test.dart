@TestOn('browser')
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flatter_for_maplibre/src/raster/maplibre_raster_header_injector.dart';
import 'package:flatter_for_maplibre/src/web/maplibre_web_protocols.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

/// The maplibre-gl-js side of the web path, against a stand-in `maplibregl`
/// that records what is registered (`flutter test --platform chrome`).
void main() {
  final protocols = <String, JSFunction>{};
  final requests = <({String url, String? header})>[];
  late JSFunction realFetch;

  setUpAll(() {
    final fake = JSObject();
    fake['addProtocol'] = ((JSString scheme, JSFunction load) {
      protocols[scheme.toDart] = load;
    }).toJS;
    globalContext['maplibregl'] = fake;
    realFetch = globalContext['fetch'] as JSFunction;
    globalContext['fetch'] = ((JSString url, web.RequestInit init) {
      requests.add((
        url: url.toDart,
        header: (init.headers as web.Headers).get('X-Map-Test'),
      ));
      final body = url.toDart.endsWith('.json')
          ? utf8.encode(
              jsonEncode({
                'tiles': ['https://tiles.example.test/{z}/{x}/{y}.png'],
              }),
            )
          : transparentTilePng;
      return Future<JSAny?>.value(web.Response(body.toJS)).toJS;
    }).toJS;
    ensureMapLibreWebProtocols();
    ensureMapLibreWebProtocols(); // once per page: the second call is a no-op
  });
  tearDownAll(() => globalContext['fetch'] = realFetch);

  Future<JSObject> load(String scheme, String url, {String type = 'image'}) {
    final params = JSObject()
      ..['url'] = url.toJS
      ..['type'] = type.toJS;
    final promise =
        protocols[scheme]!.callAsFunction(null, params, web.AbortController())
            as JSPromise<JSObject>;
    return promise.toDart;
  }

  test('registers the local scheme and the header schemes', () {
    expect(
      protocols.keys,
      unorderedEquals(['mc-local-tile', 'mc-headers+https', 'mc-headers+http']),
    );
  });

  test('local tiles resolve in-process to encoded bytes', () async {
    final server = await LocalTileServer.startServer();
    addTearDown(server.stop);
    server.register('dots', _Provider(() => transparentTilePng));
    server.register('broken', _Provider(() => throw StateError('boom')));
    String url(String route) => server
        .urlTemplate(route, 256)
        .replaceAll('{z}', '1')
        .replaceAll('{x}', '0')
        .replaceAll('{y}', '1');

    final result = await load('mc-local-tile', url('dots'));
    final data = (result['data'] as JSArrayBuffer).toDart.asUint8List();
    expect(data, transparentTilePng);
    expect((result['cacheControl'] as JSString).toDart, contains('immutable'));

    // A failed render rejects (maplibre retries) instead of a cached hole.
    await expectLater(load('mc-local-tile', url('broken')), throwsA(anything));
    await expectLater(load('mc-local-tile', url('missing')), throwsA(anything));
  });

  test(
    'extraHeaders travel through the header protocol; userAgent cannot',
    () async {
      final owner = Object();
      const template = 'https://tiles.example.test/{z}/{x}/{y}.png';
      expect(mapLibreWebRasterUrl(template), template);
      await MapLibreRasterHeaderInjector.apply([
        RasterLayerState(
          id: 'auth',
          userAgent: 'MapConductor-test',
          extraHeaders: {'X-Map-Test': 'secret'},
          source: RasterLayerSource.UrlTemplate(template: template),
        ),
      ], owner);
      final routed = mapLibreWebRasterUrl(template);
      expect(routed, 'mc-headers+$template');

      final result = await load(
        'mc-headers+https',
        routed.replaceAll('{z}/{x}/{y}', '2/1/1'),
      );
      expect(
        (result['data'] as JSArrayBuffer).toDart.lengthInBytes,
        greaterThan(0),
      );
      expect(requests.last, (
        url: 'https://tiles.example.test/2/1/1.png',
        header: 'secret',
      ));

      // A TileJSON's tile URLs come back routed through the protocol too.
      final json = await load(
        'mc-headers+https',
        'mc-headers+https://tiles.example.test/tiles.json',
        type: 'json',
      );
      final tiles = ((json['data'] as JSObject)['tiles'] as JSArray).toDart;
      expect((tiles.single as JSString).toDart, 'mc-headers+$template');

      await MapLibreRasterHeaderInjector.remove(owner);
      expect(mapLibreWebRasterUrl(template), template);
    },
  );
}

class _Provider extends TileProviderInterface {
  _Provider(this._render);
  final Uint8List? Function() _render;
  @override
  Uint8List? renderTile(TileRequest request, {bool Function()? isCancelled}) =>
      _render();
}
