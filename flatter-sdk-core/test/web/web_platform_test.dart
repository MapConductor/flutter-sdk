@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/tileserver/tile_png_encoder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

/// The web halves of the platform seams: in-process tile serving, PNG
/// inflate/deflate and browser image fetch (`flutter test --platform chrome`).
void main() {
  group('LocalTileServer in-process', () {
    late LocalTileServer server;
    setUp(() async => server = await LocalTileServer.startServer());
    tearDown(() => server.stop());

    String tileUrl(String route, {int z = 3, int x = 1, int y = 2}) => server
        .urlTemplate(route, 256)
        .replaceAll('{z}', '$z')
        .replaceAll('{x}', '$x')
        .replaceAll('{y}', '$y');

    test('hands out the mc-local-tile scheme', () {
      expect(LocalTileServer.inProcessScheme, 'mc-local-tile');
      expect(server.baseUrl, startsWith('mc-local-tile://'));
      expect(server.isRunning(), isTrue);
    });

    test('routes to the provider with the request coordinates', () async {
      final provider = _Provider((request) {
        expect((request.z, request.x, request.y), (3, 1, 2));
        return encodeTilePng(1, 1, Uint8List.fromList([255, 0, 0, 255]));
      });
      server.register('route', provider);
      final response = await LocalTileServer.resolveInProcess(tileUrl('route'));
      expect(response?.status, 200);
      expect(response?.contentType, 'image/png');
      expect(response?.bytes?.take(4), [137, 80, 78, 71]);
      expect(provider.calls, 1);
    });

    test('an empty spot is a transparent 200', () async {
      server.register('empty', _Provider((_) => null));
      final response = await LocalTileServer.resolveInProcess(tileUrl('empty'));
      expect(response?.status, 200);
      final image = MarkerTileImage.decodePng(response!.bytes!)!;
      expect(image.width, 256);
      expect(image.rgba.every((byte) => byte == 0), isTrue);
    });

    test('a failed render is 503, not a cached hole', () async {
      server.register('broken', _Provider((_) => throw StateError('boom')));
      final response = await LocalTileServer.resolveInProcess(
        tileUrl('broken'),
      );
      expect(response?.status, 503);
      expect(response?.bytes, isNull);
    });

    test('a cancelled request is 503 and does not render', () async {
      final provider = _Provider((_) => transparentTilePng);
      server.register('cancel', provider);
      final response = await LocalTileServer.resolveInProcess(
        tileUrl('cancel'),
        isCancelled: () => true,
      );
      expect(response?.status, 503);
      expect(provider.calls, 0);
    });

    test('unknown routes are 404; other servers and schemes are null', () async {
      expect(
        (await LocalTileServer.resolveInProcess(tileUrl('missing')))?.status,
        404,
      );
      final other = await LocalTileServer.startServer();
      other.register('route', _Provider((_) => transparentTilePng));
      final url = other
          .urlTemplate('route', 256)
          .replaceAll('{z}', '0')
          .replaceAll('{x}', '0')
          .replaceAll('{y}', '0');
      expect(other.baseUrl, isNot(server.baseUrl));
      expect((await LocalTileServer.resolveInProcess(url))?.status, 200);
      await other.stop();
      expect(await LocalTileServer.resolveInProcess(url), isNull);
      expect(
        await LocalTileServer.resolveInProcess('https://example.com/0/0/0.png'),
        isNull,
      );
    });

    test('file routes answer from their fallback', () async {
      server.registerFiles(
        'files',
        '',
        fallback: (path) => path == 'a/b.json'
            ? Uint8List.fromList('{}'.codeUnits)
            : null,
      );
      final hit = await LocalTileServer.resolveInProcess(
        '${server.filesUrl('files')}/a/b.json',
      );
      expect(hit?.status, 200);
      expect(hit?.contentType, 'application/json');
      final miss = await LocalTileServer.resolveInProcess(
        '${server.filesUrl('files')}/a/c.json',
      );
      expect(miss?.status, 404);
    });
  });

  test('PNG deflate and inflate round-trip in pure Dart', () {
    const size = 64;
    final rgba = Uint8List(size * size * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      rgba[i] = i % 251;
      rgba[i + 1] = (i ~/ 4) % 256;
      rgba[i + 3] = i < rgba.length ~/ 2 ? 0 : 255;
    }
    final png = encodeTilePng(size, size, rgba);
    // Real deflate, not stored blocks (which are larger than the scanlines).
    expect(png.length, lessThan(size * (size * 4 + 1) * 3 ~/ 4));
    expect(
      TransparentTilePng.bytes(256).length,
      lessThan(4096),
      reason: 'an empty 256 px tile is 263 KB of scanlines when stored',
    );
    final decoded = MarkerTileImage.decodePng(png)!;
    expect(decoded.width, size);
    expect(decoded.rgba, rgba);
    expect(MarkerTileImage.decodePng(TransparentTilePng.bytes(512)), isNotNull);
  });

  test('RemoteImageLoader fetches through the browser', () async {
    RemoteImageLoader.resetForTest();
    final png = encodeTilePng(1, 1, Uint8List.fromList([1, 2, 3, 255]));
    final blob = web.Blob(
      [png.toJS].toJS,
      web.BlobPropertyBag(type: 'image/png'),
    );
    final url = web.URL.createObjectURL(blob);
    addTearDown(() => web.URL.revokeObjectURL(url));
    final loaded = Completer<Uint8List?>();
    RemoteImageLoader.load(url, loaded.complete);
    expect(await loaded.future, png);
    expect(RemoteImageLoader.cached(url), png);

    final failed = Completer<Uint8List?>();
    RemoteImageLoader.load('file:///nowhere.png', failed.complete);
    expect(await failed.future, isNull);
  });
}

class _Provider extends TileProviderInterface {
  _Provider(this._render);
  final Uint8List? Function(TileRequest) _render;
  int calls = 0;

  @override
  Uint8List? renderTile(TileRequest request, {bool Function()? isCancelled}) {
    calls++;
    return _render(request);
  }
}
