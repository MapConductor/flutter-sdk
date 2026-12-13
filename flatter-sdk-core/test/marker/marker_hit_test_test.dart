import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

bool hits(double x, double y, double size, {double anchorY = 1}) =>
    MarkerHitTest.hitsIconRect(
        dx: x,
        dy: y,
        iconWidthPx: size,
        iconHeightPx: size,
        anchorX: 0.5,
        anchorY: anchorY,
        tolerancePx: 14);

MarkerScreenRect rect(double x, double y,
        {double width = 48, double anchorX = 0.5}) =>
    MarkerScreenRect(
        anchorScreen: Offset(x, y),
        widthPx: width,
        heightPx: 48,
        anchorX: anchorX,
        anchorY: 1);

void main() {
  test('anchor point hits', () => expect(hits(0, 0, 48), isTrue));
  test('bottom anchored icons extend upward', () {
    expect(hits(0, -48, 48), isTrue);
    expect(hits(0, -61.5, 48), isTrue);
    expect(hits(0, -62.5, 48), isFalse);
  });
  test('below the anchor only tolerance applies', () {
    expect(hits(0, 13.5, 48), isTrue);
    expect(hits(0, 14.5, 48), isFalse);
  });
  test('horizontal bounds use half the width', () {
    expect(hits(37.5, 0, 48), isTrue);
    expect(hits(38.5, 0, 48), isFalse);
    expect(hits(-37.5, 0, 48), isTrue);
  });
  test('large icons hit beyond a fixed radius', () {
    expect(hits(0, -100, 120), isTrue);
    expect(hits(55, 0, 120), isTrue);
  });
  test('small icons miss at a distance', () {
    expect(hits(0, -40, 16), isFalse);
    expect(hits(30, 0, 16), isFalse);
  });
  test('center anchor expands both ways', () {
    expect(hits(0, -24, 48, anchorY: 0.5), isTrue);
    expect(hits(0, 24, 48, anchorY: 0.5), isTrue);
    expect(hits(0, 38.5, 48, anchorY: 0.5), isFalse);
  });
  test('icon under the finger beats a nearer tip', () {
    final labelled = rect(0, 100, width: 200, anchorX: 0.12);
    final nearer = rect(150, 70);
    expect(
        MarkerHitPick.pickIndex(
            const Offset(150, 80), [nearer, labelled], 14),
        1);
  });
  test('frontmost wins when two icons overlap', () {
    expect(
        MarkerHitPick.pickIndex(
          const Offset(100, 90),
          [rect(100, 100), rect(100, 120)],
          14,
        ),
        1);
  });
  test('tolerance applies only when no icon is under the finger', () {
    final rects = [rect(100, 100), rect(140, 100)];
    expect(MarkerHitPick.pickIndex(const Offset(170, 105), rects, 40), 1);
    expect(MarkerHitPick.pickIndex(const Offset(400, 400), rects, 14),
        isNull);
  });
  test('search bounds work when projection rounds to whole pixels', () {
    Offset project(GeoPointInterface p) {
      const worldPx = 262144.0;
      final x = (p.longitude + 180) / 360 * worldPx;
      final s = math.sin(p.latitude * math.pi / 180);
      final y = (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * worldPx;
      return Offset(x.roundToDouble(), y.roundToDouble());
    }

    const tap = GeoPoint.fromLatLong(21.31, -157.86);
    final bounds =
        MarkerHitPick.searchBounds(tap, project(tap), project, density: 2)!;
    final halfWidth =
        (bounds.northEast!.longitude - bounds.southWest!.longitude) / 2;
    expect(halfWidth, inInclusiveRange(0.63, 0.77));
  });
  test('density defaults to ResourceProvider like Android', () {
    Offset project(GeoPointInterface p) =>
        Offset(p.longitude * 1000, -p.latitude * 1000);
    const tap = GeoPoint.fromLatLong(35.0, 139.0);
    addTearDown(() => ResourceProvider.init(const DisplayMetrics()));
    ResourceProvider.init(const DisplayMetrics(density: 3));
    final implicit = MarkerHitPick.searchBounds(tap, project(tap), project)!;
    final explicit =
        MarkerHitPick.searchBounds(tap, project(tap), project, density: 3)!;
    expect(implicit.northEast!.longitude, explicit.northEast!.longitude);

    // A tap 30 px below the tip misses at density 1 (14 px tolerance) but
    // hits at density 3 (42 px).
    final state = MarkerState(position: tap);
    expect(
        MarkerHitTest.hitsIcon(
            touchScreen: const Offset(0, 30),
            markerScreen: const Offset(0, 0),
            state: state),
        isTrue);
    ResourceProvider.init(const DisplayMetrics());
    expect(
        MarkerHitTest.hitsIcon(
            touchScreen: const Offset(0, 30),
            markerScreen: const Offset(0, 0),
            state: state),
        isFalse);
  });
}
