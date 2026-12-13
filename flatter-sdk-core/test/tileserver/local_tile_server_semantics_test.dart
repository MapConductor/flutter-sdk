@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class Provider extends TileProviderInterface {
  Provider(this.render, {this.prepare});

  final FutureOr<Uint8List?> Function(TileRequest, bool Function()) render;
  final FutureOr<void> Function(TileRequest, bool Function())? prepare;

  @override
  FutureOr<Uint8List?> renderTile(TileRequest request,
          {bool Function()? isCancelled}) =>
      render(request, isCancelled ?? () => false);

  @override
  FutureOr<void> prepareTile(TileRequest request,
          {required bool Function() isCancelled}) =>
      prepare?.call(request, isCancelled);
}

void main() {
  late LocalTileServer server;
  late HttpClient client;

  setUp(() async {
    client = HttpClient();
    server = await LocalTileServer.startServer();
  });

  tearDown(() async {
    client.close(force: true);
    await server.stop();
  });

  Future<({int status, String? cache, String? retry, Uint8List bytes})> get(
      String url) async {
    final response = await (await client.getUrl(Uri.parse(url))).close();
    final bytes = BytesBuilder();
    await for (final chunk in response) {
      bytes.add(chunk);
    }
    return (
      status: response.statusCode,
      cache: response.headers.value(HttpHeaders.cacheControlHeader),
      retry: response.headers.value(HttpHeaders.retryAfterHeader),
      bytes: bytes.takeBytes()
    );
  }

  String tile(String route, {int size = 256, String y = '0.png', int z = 0}) =>
      '${server.baseUrl}/tiles/$route/$size/$z/0/$y';

  test('unknown route is 404', () async {
    expect((await get(tile('missing'))).status, 404);
  });

  test('empty tiles are cacheable PNGs at the requested dimensions', () async {
    server.register('empty', Provider((_, __) => null));
    final result = await get(tile('empty'));
    expect(result.status, 200);
    expect(result.cache, contains('immutable'));
    expect(result.bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final header = ByteData.sublistView(result.bytes);
    expect(header.getUint32(16), 256);
    expect(header.getUint32(20), 256);
    final idatSize = header.getUint32(33);
    final decoded = zlib.decode(result.bytes.sublist(41, 41 + idatSize));
    expect(decoded.length, 256 * (256 * 4 + 1));
    expect(decoded.every((byte) => byte == 0), isTrue);
  });

  test('retina empty tile dimensions match the requested ratio', () async {
    int? ratio;
    server.register('retina', Provider((request, _) {
      ratio = request.pixelRatio;
      return null;
    }));
    final result = await get(tile('retina', y: '0@2x.png'));
    expect(result.status, 200);
    expect(ratio, 2);
    final header = ByteData.sublistView(result.bytes);
    expect(header.getUint32(16), 512);
    expect(header.getUint32(20), 512);
  });

  test('render failure uses 503, retry-after and no-store', () async {
    server.register('failure', Provider((_, __) => throw StateError('boom')));
    final result = await get(tile('failure'));
    expect(result.status, 503);
    expect(result.cache, contains('no-store'));
    expect(result.retry, '1');
  });

  test('level-gated tiles never invoke the provider', () async {
    server.register(
        'gated', Provider((_, __) => throw StateError('unexpected render')));
    server.setLevelGate('gated', (level) => level == 1);
    final result = await get(tile('gated', z: 1));
    expect(result.status, 200);
    expect(result.cache, contains('no-store'));
  });

  test('tile preparation cannot block a ready tile from rendering', () async {
    final entered = Completer<void>();
    final unblock = Completer<void>();
    addTearDown(() {
      if (!unblock.isCompleted) unblock.complete();
    });
    server.register(
        'slow',
        Provider(
          (_, __) => Uint8List.fromList([1]),
          prepare: (_, __) {
            entered.complete();
            return unblock.future;
          },
        ));
    server.register('ready', Provider((_, __) => Uint8List.fromList([2])));
    final waiting = get(tile('slow'));
    await entered.future;
    expect((await get(tile('ready')).timeout(const Duration(seconds: 2))).bytes,
        [2]);
    unblock.complete();
    expect((await waiting).bytes, [1]);
  });

  test('in-process rendering includes cache keys and respects cancellation',
      () async {
    server.register('local', Provider((_, __) => Uint8List.fromList([3])));
    final url = '${server.baseUrl}/tiles/local/256/version/0/0/0.png?v=test';
    expect(await server.renderLocalTile(url), [3]);
    expect(await server.renderLocalTile(url, isCancelled: () => true), isNull);
  });

  test('registered files and documents are returned from their own routes',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('mapconductor-tiles-');
    addTearDown(() => directory.delete(recursive: true));
    await File('${directory.path}/tile.mvt').writeAsBytes([1]);
    server.registerFiles('pkg', directory.path,
        fallback: (path) =>
            path == 'fallback.mvt' ? Uint8List.fromList([2]) : null);
    server.registerDocument(
        'style', 'application/json', Uint8List.fromList([123, 125]));
    expect((await get('${server.filesUrl('pkg')}/tile.mvt')).bytes, [1]);
    final fallback = await get('${server.filesUrl('pkg')}/fallback.mvt');
    expect(fallback.bytes, [2]);
    expect(fallback.cache, contains('no-store'));
    expect((await get(server.documentUrl('style'))).bytes, [123, 125]);
  });
}
