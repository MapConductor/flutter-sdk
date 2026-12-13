import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/tileserver/tile_png_encoder.dart';
import 'package:flutter_test/flutter_test.dart';

class _Icon implements MarkerIconInterface {
  _Icon(List<int> rgba)
      : _bytes = encodeTilePng(1, 1, Uint8List.fromList(rgba));

  final Uint8List _bytes;
  @override
  final anchor = const Offset(.5, .5);
  @override
  double get iconSize => 4;
  @override
  double get scale => 1;
  @override
  Offset get infoAnchor => anchor;
  @override
  bool get debug => false;
  @override
  BitmapIcon toBitmapIcon() => BitmapIcon(
      bitmap: _bytes,
      anchor: anchor,
      size: const Size(4, 4));
}

class _LabelIcon extends _Icon implements MarkerTileIconParts {
  _LabelIcon(super.rgba, this.label);
  final _Icon label;
  @override
  ({BitmapIcon body, MarkerTileLabel? label}) tileParts() => (
        body: toBitmapIcon(),
        label: MarkerTileLabel(label.toBitmapIcon(),
            centerOffsetX: 0, centerOffsetY: 0)
      );
}

List<int> _pixel(Uint8List tile, int x, int y) {
  final image = MarkerTileImage.decodePng(tile)!;
  final start = (y * image.width + x) * 4;
  return image.rgba.sublist(start, start + 4);
}

void main() {
  const red = [255, 0, 0, 255];
  const blue = [0, 0, 255, 255];
  const top = TileRequest(x: 0, y: 0, z: 1);
  const bottom = TileRequest(x: 0, y: 1, z: 1);
  late MarkerManager<Object> manager;

  void put(String id, double longitude,
      {MarkerIconInterface? icon, int? zIndex, bool tiling = true}) {
    manager.registerEntity(MarkerEntity(
        marker: null,
        state: MarkerState(
            id: id,
            position: GeoPoint.fromLatLong(0, longitude),
            icon: icon,
            zIndex: zIndex),
        tiling: tiling));
  }

  setUp(() => manager = MarkerManager());

  test('an icon crosses the date line and the north/south tile boundary', () {
    put('pin', -180);
    final renderer = MarkerTileRenderer(
        markerManager: manager, defaultIcon: _Icon(red), tileSize: 16);
    expect(_pixel(renderer.renderTile(top)!, 0, 15), red);
    expect(_pixel(renderer.renderTile(bottom)!, 0, 0), red);
    expect(
        _pixel(
            renderer.renderTile(const TileRequest(x: 1, y: 1, z: 1))!, 15, 0),
        red);
    expect(renderer.renderTile(const TileRequest(x: -2, y: 0, z: 1)),
        renderer.renderTile(top));
  });

  test('tile cache tracks revisions and preserves cached bytes', () {
    put('bottom', -90);
    put('top', -90, icon: _Icon(blue), zIndex: 10);
    put('native', -90, icon: _Icon(red), zIndex: 100, tiling: false);
    final renderer = MarkerTileRenderer(
        markerManager: manager, defaultIcon: _Icon(red), tileSize: 16);
    final tile = renderer.renderTile(bottom)!;
    expect(_pixel(tile, 8, 0), blue);
    tile.fillRange(0, tile.length, 0);
    expect(_pixel(renderer.renderTile(bottom)!, 8, 0), blue);
    renderer.clear();
    expect(_pixel(renderer.renderTile(bottom)!, 8, 0), blue);
    manager.removeEntity('top');
    expect(_pixel(renderer.renderTile(bottom)!, 8, 0), red);
    manager.removeEntity('bottom');
    expect(renderer.renderTile(bottom), isNull);
  });

  test('world decluttering keeps the labelled winner on both sides of a seam',
      () {
    put('label', -90, icon: _LabelIcon(blue, _Icon(red)));
    put('higher', -89, icon: _Icon(blue), zIndex: 10);
    final renderer = MarkerTileRenderer(
        markerManager: manager,
        defaultIcon: _Icon(blue),
        tileSize: 16,
        options: const MarkerTilingOptions(declutterPx: 8));
    expect(_pixel(renderer.renderTile(top)!, 8, 15), red);
    expect(_pixel(renderer.renderTile(bottom)!, 8, 0), red);
  });

  test('display zoom and ratio affect the icon size and callback', () {
    final zooms = <int>[];
    put('pin', -90);
    final renderer = MarkerTileRenderer(
        markerManager: manager,
        defaultIcon: _Icon(red),
        tileSize: 16,
        displayTileZoom: 2,
        options: MarkerTilingOptions(iconScaleCallback: (_, zoom) {
          zooms.add(zoom);
          return 1;
        }));
    final tile = renderer
        .renderTile(const TileRequest(x: 0, y: 1, z: 1, pixelRatio: 2))!;
    expect(MarkerTileImage.decodePng(tile)!.width, 32);
    expect(_pixel(tile, 14, 0), red);
    expect(_pixel(tile, 13, 0), [0, 0, 0, 0]);
    expect(zooms, [2]);
  });
}
