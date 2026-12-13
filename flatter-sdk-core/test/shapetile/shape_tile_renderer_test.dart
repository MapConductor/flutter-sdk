@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/shapetile/gl_shape_rasterizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flatter_sdk_core/src/polygon/polygon_tile_geometry.dart'
    show TilePolygon;

const red = 0xffff0000;
const green = 0xff00ff00;
const blue = 0xff0000ff;

int argb(Uint8List bytes, int size, int x, int y) {
  final i = (y * size + x) * 4;
  return bytes[i + 3] * 16777216 +
      bytes[i] * 65536 +
      bytes[i + 1] * 256 +
      bytes[i + 2];
}

({int size, Uint8List bytes}) decode(Uint8List png) {
  expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
  final data = ByteData.sublistView(png);
  final size = data.getUint32(16);
  expect(data.getUint32(20), size);
  final rows = zlib.decode(png.sublist(41, 41 + data.getUint32(33)));
  final stride = size * 4;
  final pixels = Uint8List(stride * size);
  for (var y = 0; y < size; y++) {
    final row = y * (stride + 1);
    expect(rows[row], 0);
    pixels.setRange(y * stride, (y + 1) * stride, rows, row + 1);
  }
  return (size: size, bytes: pixels);
}

List<GeoPoint> box(double south, double west, double north, double east) => [
      GeoPoint.fromLatLong(south, west),
      GeoPoint.fromLatLong(south, east),
      GeoPoint.fromLatLong(north, east),
      GeoPoint.fromLatLong(north, west),
    ];

void main() {
  late LocalTileServer server;

  setUp(() async => server = await LocalTileServer.startServer());
  tearDown(() => server.stop());

  test('bitmap RGBA matches decoded PNG for both pixel ratios', () async {
    final renderer = PolygonTileRenderer();
    addTearDown(renderer.clear);
    expect(renderer.renderBitmap(0, 0, 0), isNull);
    TilePolygon polygon(double east, int color) => TilePolygon.from(
        PolygonState(points: box(-45, -60, 45, east), fillColor: Color(color)))!;
    final shape = polygon(60, red);
    expect(shape.sameBox(polygon(60, blue)), isTrue);
    expect(shape.sameBox(polygon(61, red)), isFalse);
    renderer.setPolygons([shape]);
    for (final ratio in [1, 2]) {
      final bytes = renderer.renderBitmap(0, 0, 0, pixelRatio: ratio)!;
      final png = await renderer
          .renderTile(TileRequest(x: 0, y: 0, z: 0, pixelRatio: ratio));
      final decoded = decode(png!);
      expect(bytes.length, 256 * 256 * 4 * ratio * ratio);
      expect(argb(bytes, decoded.size, 128 * ratio, 128 * ratio), red);
      expect(bytes, orderedEquals(decoded.bytes));
    }
  });

  test(
      'polyline equality includes the native handle and excludes cached bounds',
      () {
    final state = PolylineState(points: box(-5, -5, 5, 5));
    final first = PolylineEntity(polyline: 'a', state: state);
    final second = PolylineEntity(polyline: 'a', state: state);
    expect(first.bounds.isEmpty, isFalse);
    expect(first, second);
    expect(first.hashCode, second.hashCode);
    expect(first, isNot(PolylineEntity(polyline: 'b', state: state)));
  });

  test('camera hash uses resolved angles and excludes field of view', () {
    const origin = GeoPoint.fromLatLong(0, 0);
    final a = MapCameraPosition(position: origin, paddings: null);
    final b = MapCameraPosition(
        position: origin,
        paddings: null,
        zoom: 0,
        bearing: 0,
        tilt: 0,
        fov: 60);
    expect(a.hashCode, 0);
    expect(b.hashCode, a.hashCode);
    expect(b.copy(zoom: 2).hashCode, isNot(a.hashCode));
  });

  test(
      'filtering keeps slots, evicts cached pixels and restores matching geometry',
      () async {
    final tiles = CircleTileSet(server: server);
    addTearDown(tiles.dispose);
    CircleState circle(String id, double lng) => CircleState(
        id: id,
        center: GeoPoint.fromLatLong(35, lng),
        radiusMeters: 800000,
        fillColor: Color(red),
        zIndex: 1);
    final west = circle('west', -60), east = circle('east', 60);
    const request = TileRequest(x: 0, y: 0, z: 1);
    await tiles.setCircles([west, east]);
    final item = tiles.renderer.itemAt(0);
    final png = await tiles.renderer.renderTile(request);
    expect(png, isNotNull);
    await tiles.setCircles([east]);
    expect(tiles.renderer.itemAt(0), same(item));
    expect(tiles.shapes.ids(), {'east'});
    expect(tiles.shapes.sources(0, 0, 1, 1), [east]);
    expect(await tiles.renderer.renderTile(request), isNull);
    final restored = circle('west', -60);
    await tiles.setCircles([restored, east]);
    expect(tiles.renderer.itemAt(0), same(item));
    expect(tiles.shapes.source('west'), same(restored));
    expect(await tiles.renderer.renderTile(request), png);
    restored.fillColor = Color(green);
    await tiles.setCircles([restored, east]);
    expect(tiles.renderer.itemAt(0), isNot(same(item)));
    expect(await tiles.renderer.renderTile(request), isNot(png));
    await tiles.setCircles([east, restored]);
    expect(tiles.renderer.itemAt(0)!.longitude, 60);
    tiles.dispose();
    expect(tiles.renderer.itemAt(0), isNull);
    final empty = <Object?>[];
    tiles.renderer.forEachItem([1, 0], () {}, (index, item) => empty.add(item));
    expect(empty, [null, null]);
  });

  test('an in-flight tile cannot refill the cache after its circle is hidden',
      () async {
    final started = Completer<void>();
    final finish = Completer<Uint8List>();
    final tiles = CircleTileSet(
        server: server,
        rasterize: (scene, cancelled) {
          started.complete();
          return finish.future;
        });
    addTearDown(tiles.dispose);
    final a = CircleState(
        id: 'a',
        center: const GeoPoint.fromLatLong(35, -60),
        radiusMeters: 800000,
        fillColor: Color(red));
    final b = CircleState(
        id: 'b',
        center: const GeoPoint.fromLatLong(35, 60),
        radiusMeters: 800000,
        fillColor: Color(blue));
    await tiles.setCircles([a, b]);
    const request = TileRequest(x: 0, y: 0, z: 1);
    final drawing = tiles.renderer.renderTile(request);
    await started.future;
    await tiles.setCircles([b]);
    finish.complete(Uint8List.fromList([1]));
    await drawing;
    expect(await tiles.renderer.renderTile(request), isNull);
    expect(tiles.shapes.filterTileable([a, b], (_) => false), [a, b]);
    a.radiusMeters += 100;
    expect(tiles.shapes.filterTileable([a, b], (_) => false), [b]);
  });

  test('matching polygon winding still cuts the hole out of the PNG', () async {
    final tiles = PolygonTileSet(server: server);
    addTearDown(tiles.dispose);
    await tiles.setPolygons([
      PolygonState(
          points: box(-45, -60, 45, 60),
          holes: [box(-10, -10, 10, 10)],
          fillColor: Color(red),
          strokeColor: Color(blue),
          strokeWidth: 4),
    ]);
    final tile = decode((await tiles.renderer
        .renderTile(const TileRequest(x: 0, y: 0, z: 0)))!);
    expect(argb(tile.bytes, tile.size, 128, 128), 0);
    expect(argb(tile.bytes, tile.size, 110, 128), red);
    expect(argb(tile.bytes, tile.size, 120, 128), red);
    expect(argb(tile.bytes, tile.size, 85, 128), blue);
  });

  test('retina line is continuous across the boundary of adjacent tiles',
      () async {
    final tiles = PolylineTileSet(server: server);
    addTearDown(tiles.dispose);
    await tiles.setPolylines([
      PolylineState(points: const [
        GeoPoint.fromLatLong(30, -20),
        GeoPoint.fromLatLong(30, 20)
      ], strokeColor: Color(green), strokeWidth: 6),
    ]);
    final west = decode((await tiles.renderer
        .renderTile(const TileRequest(x: 0, y: 0, z: 1, pixelRatio: 2)))!);
    final east = decode((await tiles.renderer
        .renderTile(const TileRequest(x: 1, y: 0, z: 1, pixelRatio: 2)))!);
    expect(west.size, 512);
    expect(east.size, west.size);
    final edge = [
      for (var y = 0; y < west.size; y++) argb(west.bytes, west.size, 511, y)
    ];
    expect(edge, [
      for (var y = 0; y < east.size; y++) argb(east.bytes, east.size, 0, y)
    ]);
    expect(edge.where((value) => value == green), hasLength(12));
  });

  test('overlapping subpixel circles record only the top circle', () async {
    final tiles = CircleTileSet(server: server);
    addTearDown(tiles.dispose);
    const point = GeoPoint.fromLatLong(35, 139);
    await tiles.setCircles([
      CircleState(
          id: 'top',
          center: point,
          radiusMeters: 4,
          fillColor: Color(red),
          zIndex: 10),
      CircleState(
          id: 'bottom',
          center: point,
          radiusMeters: 4,
          fillColor: Color(blue),
          zIndex: 0),
    ]);
    final scene =
        tiles.renderer.buildScene(const TileRequest(x: 0, y: 0, z: 0))!;
    final command = scene.commands.single as ShapeCircleCommand;
    expect(command.kind, 1);
    expect(command.fill, red);
    final rgba = GlShapeRasterizer.renderRgba(scene, () => false);
    expect(argb(rgba, 256, command.x.toInt(), command.y.toInt()), red);
    expect(rgba.where((byte) => byte != 0), hasLength(2));
  });

  test(
      'an update invalidates affected tiles without discarding the other cached tiles',
      () async {
    var draws = 0;
    final tiles = CircleTileSet(
        server: server,
        rasterize: (scene, cancelled) {
          draws++;
          return GlShapeRasterizer.render(scene, cancelled);
        });
    addTearDown(tiles.dispose);
    final west = CircleState(
        id: 'west',
        center: const GeoPoint.fromLatLong(35, -60),
        radiusMeters: 800000,
        fillColor: Color(red));
    final east = CircleState(
        id: 'east',
        center: const GeoPoint.fromLatLong(35, 60),
        radiusMeters: 800000,
        fillColor: Color(blue));
    final template = await tiles.setCircles([west, east]);
    const westTile = TileRequest(x: 0, y: 0, z: 1);
    const eastTile = TileRequest(x: 1, y: 0, z: 1);
    final previousWest = await tiles.renderer.renderTile(westTile);
    final previousEast = await tiles.renderer.renderTile(eastTile);
    expect(draws, 2);
    west.fillColor = Color(green);
    tiles.update(west);
    await tiles.shapes.flush();
    expect(tiles.template(), isNot(template));
    expect(await tiles.renderer.renderTile(eastTile), previousEast);
    expect(draws, 2);
    expect(await tiles.renderer.renderTile(westTile), isNot(previousWest));
    expect(draws, 3);
    tiles.remove('west');
    expect(tiles.has('west'), isFalse);
    expect(await tiles.renderer.renderTile(westTile), isNull);
  });

  test('cancelled rendering throws and does not cache a transparent result',
      () async {
    final tiles = CircleTileSet(server: server);
    addTearDown(tiles.dispose);
    await tiles.setCircles([
      CircleState(
          center: const GeoPoint.fromLatLong(35, 139),
          radiusMeters: 4,
          fillColor: Color(red)),
    ]);
    const request = TileRequest(x: 0, y: 0, z: 0);
    await expectLater(
        tiles.renderer.renderTile(request, isCancelled: () => true),
        throwsA(isA<ShapeTileRenderCancelled>()));
    expect(await tiles.renderer.renderTile(request), isNotNull);
  });

  test('tiler publishes a real HTTP template and clears its route', () async {
    final tiler = PolygonTiler(
        server: server,
        options: const PolygonTilingOptions(minPolygonCount: 1));
    addTearDown(tiler.dispose);
    final templates = <String?>[];
    tiler.onTemplate = (template, _) => templates.add(template);
    final state = PolygonState(
        id: 'square', points: box(-10, -10, 10, 10), fillColor: Color(red));
    final native =
        PolygonState(id: 'geodesic', points: state.points, geodesic: true);
    expect(await tiler.route([state, native]), {'square'});
    final url = templates.single!
        .replaceFirst('{z}', '0')
        .replaceFirst('{x}', '0')
        .replaceFirst('{y}', '0');
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final response = await (await client.getUrl(Uri.parse(url))).close();
    expect(response.statusCode, 200);
    final output = BytesBuilder();
    await for (final chunk in response) {
      output.add(chunk);
    }
    final png = decode(output.takeBytes());
    expect(argb(png.bytes, png.size, 128, 128), red);
    final changed = Completer<void>();
    tiler.onTemplate = (template, _) {
      templates.add(template);
      if (!changed.isCompleted) changed.complete();
    };
    state.fillColor = Color(blue);
    tiler.update(state);
    await changed.future;
    expect(templates[1], isNot(templates[0]));
    await tiler.clear();
    expect(templates.last, isNull);
    expect(await server.renderLocalTile(url), isNull);
  });
}
