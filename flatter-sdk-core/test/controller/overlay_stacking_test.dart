import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bottomToTop = [
    OverlayKind.RasterLayer,
    OverlayKind.GroundImage,
    OverlayKind.Polygon,
    OverlayKind.Circle,
    OverlayKind.Polyline,
    OverlayKind.Marker,
  ];

  test('bands match Android from bottom to top', () {
    expect(OverlayStacking.BOTTOM_TO_TOP, bottomToTop);
  });

  test('even extreme z-index values stay inside their bands', () {
    const extremes = [-2147483648, -35000000, -1, 0, 1, 1000, 2147483647];
    for (var i = 0; i < bottomToTop.length - 1; i++) {
      for (final lower in extremes) {
        for (final upper in extremes) {
          expect(OverlayStacking.flatZIndex(bottomToTop[i], lower),
              lessThan(OverlayStacking.flatZIndex(bottomToTop[i + 1], upper)));
        }
      }
    }
  });

  test('flat z-index preserves order inside a band', () {
    final flat = [-1000, -10, -1, 0, 1, 2, 10, 1000]
        .map((z) => OverlayStacking.flatZIndex(OverlayKind.Polygon, z))
        .toList();
    expect(flat, [...flat]..sort());
    expect(flat.toSet(), hasLength(flat.length));
  });

  test('equal keys insert above earlier layers and ignore the basemap', () {
    final stack = OverlayLayerStack()
      ..put('pg-0a', const OverlayStackingKey(kind: OverlayKind.Polygon))
      ..put('pg-0b', const OverlayStackingKey(kind: OverlayKind.Polygon))
      ..put('pg-3',
          const OverlayStackingKey(kind: OverlayKind.Polygon, zIndex: 3));
    const ids = ['pg-0a', 'basemap', 'pg-0b', 'pg-3'];
    expect(
        stack.beforeId(
            ids, const OverlayStackingKey(kind: OverlayKind.Polygon)),
        'pg-3');
    stack.remove('pg-3');
    expect(
        stack.beforeId(
            ids, const OverlayStackingKey(kind: OverlayKind.Polygon)),
        isNull);
  });

  test('insertion order does not change the ordering of bands', () {
    final shuffled = [
      bottomToTop[3],
      bottomToTop[0],
      bottomToTop[5],
      bottomToTop[1],
      bottomToTop[4],
      bottomToTop[2]
    ];
    for (final order in [bottomToTop, bottomToTop.reversed, shuffled]) {
      final ids = <String>[];
      final stack = OverlayLayerStack();
      for (final kind in order) {
        final key = OverlayStackingKey(kind: kind);
        final before = stack.beforeId(ids, key);
        ids.insert(
            before == null ? ids.length : ids.indexOf(before), kind.name);
        stack.put(kind.name, key);
      }
      expect(ids, bottomToTop.map((kind) => kind.name));
    }
  });
}
