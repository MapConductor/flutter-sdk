import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/shapetile/shape_tile_storage.dart';
import 'package:flatter_sdk_core/src/shapetile/shape_tile_renderer.dart';
import 'package:flatter_sdk_core/src/circle/circle_tile_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final painter = CircleTilePainter();
  TileCircle circle(double width) => TileCircle.from(CircleState(
      center: const GeoPoint.fromLatLong(0, 0),
      radiusMeters: 1000,
      strokeWidth: width))!;
  test(
      'copy-on-write retains unmodified bounds and a conservative stroke limit',
      () {
    final old =
        MemoryShapeTileStorage<TileCircle>([circle(7), circle(1)], painter);
    final next = old.updated([(0, null), (3, circle(9))]);
    expect(next.size, 2);
    expect(old[0], isNotNull);
    expect(next.bbox(0), isNull);
    expect(next.bbox(1), same(old.bbox(1)));
    expect(next.maxStroke, old.maxStroke);
    final seen = <TileCircle?>[];
    var checks = 0;
    next.forEachItem([1, 0, -1], () => checks++, (i, item) => seen.add(item));
    expect(seen, [old[1], null, null]);
    expect(checks, 1);
    old.retain();
    old.release();
    old.release();
    expect(old.retain, throwsStateError);
    next.release();
  });
  test(
      'cancelled index build releases the replacement and preserves the installed model',
      () {
    final renderer = ShapeTileRenderer(
        painter: painter, rasterize: (scene, cancelled) => null);
    final original = MemoryShapeTileStorage<TileCircle>([circle(2)], painter);
    renderer.setStorage(original);
    final pending = MemoryShapeTileStorage<TileCircle>([circle(5)], painter);
    expect(
        () => renderer.setStorage(pending,
            checkCancelled: () => throw const ShapeTileRenderCancelled()),
        throwsA(isA<ShapeTileRenderCancelled>()));
    expect(pending.retain, throwsStateError);
    expect(renderer.maxStroke, original.maxStroke);
    renderer.replace([]);
    expect(original.retain, throwsStateError);
  });
}
