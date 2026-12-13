@TestOn('vm')
library;

import 'dart:math' as math;
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

const tileSize = 512.0, declutterPx = 14.0, halfExtentPx = 10.0;

// Kotlin's ULong generator uses wrapping 64-bit arithmetic.
List<MarkerEntity<int>> markers(int count) {
  var seed = 12345;
  double next() {
    seed = seed * 6364136223846793005 + 1442695040888963407;
    return (seed >>> 11) / (1 << 53);
  }

  return List.generate(
      count,
      (i) => MarkerEntity(
          marker: i,
          state: MarkerState(
              id: '$i',
              position: GeoPoint.fromLatLong(
                  35.5 + next() * .4, 139.5 + next() * .5))));
}

GeoRectBounds tileBounds(int x, int y, int z) {
  final n = 1 << z;
  double lon(int tx) => tx / n * 360 - 180;
  double lat(int ty) {
    final r = math.pi * (1 - 2 * ty / n);
    return math.atan((math.exp(r) - math.exp(-r)) / 2) * 180 / math.pi;
  }

  return GeoRectBounds(
      southWest: GeoPoint.fromLatLong(lat(y + 1), lon(x)),
      northEast: GeoPoint.fromLatLong(lat(y), lon(x + 1)));
}

({GeoRectBounds expanded, List<MarkerEntityInterface<int>> kept, bool thinned})
    ask(MarkerGridIndex<int> index, int x, int y, int z) {
  final bounds = tileBounds(x, y, z);
  final sw = bounds.southWest!, ne = bounds.northEast!;
  final dy = ne.latitude - sw.latitude, dx = ne.longitude - sw.longitude;
  const pad = halfExtentPx / tileSize;
  final expanded = GeoRectBounds(
      southWest:
          GeoPoint.fromLatLong(sw.latitude - dy * pad, sw.longitude - dx * pad),
      northEast: GeoPoint.fromLatLong(
          ne.latitude + dy * pad, ne.longitude + dx * pad));
  final thinned = index.inBoundsThinned(
      expanded, math.max(dx, dy) * declutterPx / tileSize);
  return (
    expanded: expanded,
    kept: thinned ?? index.inBounds(expanded),
    thinned: thinned != null
  );
}

void main() {
  test('adjacent tiles agree on the markers they share', () {
    final all = markers(144183);
    final index = MarkerGridIndex<int>(() => all);
    int checked = 0, thinnedPairs = 0;
    for (int z = 9; z <= 14; z++) {
      final n = 1 << z;
      final x = ((139.75 + 180) / 360 * n).toInt();
      final lat = 35.68 * math.pi / 180;
      final y =
          ((1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n)
              .toInt();
      for (final (dx, dy) in [(1, 0), (0, 1)]) {
        final a = ask(index, x, y, z), b = ask(index, x + dx, y + dy, z);
        if (a.kept.isEmpty || b.kept.isEmpty) continue;
        checked++;
        if (a.thinned) thinnedPairs++;
        final ids = b.kept.map((e) => e.state.id).toSet();
        final missing = a.kept.where((e) =>
            b.expanded.contains(e.state.position) && !ids.contains(e.state.id));
        expect(missing.length, 0,
            reason: 'z=$z d=($dx,$dy) thinned=${a.thinned}');
      }
    }
    expect(checked, greaterThanOrEqualTo(8));
    expect(thinnedPairs, greaterThanOrEqualTo(4));
  });
}
