import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeHolder extends MapViewHolderInterface<Object, Object> {
  FakeHolder({this.unresolved = const {}});

  @override
  final mapView = Object();
  @override
  final map = Object();

  final Set<Offset> unresolved;
  final requested = <Offset>[];

  @override
  Size viewportSizePx() => const Size(100, 200);

  @override
  Offset? toScreenOffset(GeoPointInterface position) => null;

  @override
  GeoPoint? fromScreenOffsetSync(Offset offset) {
    requested.add(offset);
    if (unresolved.contains(offset)) return null;
    return GeoPoint.fromLatLong(50 - offset.dy / 200 * 100, offset.dx / 100 * 10);
  }
}

void main() {
  const size = Size(100, 200);
  const topLeft = Offset(0, 0);

  test('corners correspond to their screen positions', () {
    final region = FakeHolder().buildVisibleRegion(size: size)!;
    expect(region.nearLeft, const GeoPoint.fromLatLong(-50, 0));
    expect(region.farRight, const GeoPoint.fromLatLong(50, 10));
  });

  test('bounds contain all four corners', () {
    final region = FakeHolder().buildVisibleRegion(size: size)!;
    for (final corner in [
      region.nearLeft,
      region.nearRight,
      region.farLeft,
      region.farRight,
    ]) {
      expect(region.bounds.contains(corner!), isTrue);
    }
  });

  test('inset requests points inside the viewport', () {
    final holder = FakeHolder();
    holder.buildVisibleRegion(inset: 1);
    expect(holder.requested, [
      const Offset(1, 199),
      const Offset(99, 199),
      const Offset(1, 1),
      const Offset(99, 1),
    ]);
  });

  test('missing corner rejects the region by default', () {
    final holder = FakeHolder(unresolved: {topLeft});
    expect(holder.buildVisibleRegion(size: size), isNull);
  });

  test('missing corner is preserved when partial regions are allowed', () {
    final holder = FakeHolder(unresolved: {topLeft});
    final region =
        holder.buildVisibleRegion(size: size, requireAllCorners: false)!;
    expect(region.farLeft, isNull);
    expect(region.nearLeft, isNotNull);
    expect(region.bounds.contains(region.nearRight!), isTrue);
  });

  test('region is absent when no corner resolves', () {
    final holder = FakeHolder(unresolved: {
      topLeft,
      const Offset(100, 0),
      const Offset(0, 200),
      const Offset(100, 200),
    });
    expect(holder.buildVisibleRegion(size: size, requireAllCorners: false),
        isNull);
  });
}
