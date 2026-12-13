import 'dart:async';
import 'dart:convert';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const a = GeoPoint.fromLatLong(0, 0),
      b = GeoPoint.fromLatLong(0, 1),
      c = GeoPoint.fromLatLong(1, 1);
  const ring = [a, b, c];
  test('GeoJSON closes each ring without mutating its input', () {
    final feature = jsonDecode(OverlayGeoJson.polygonFeature(
        const PolygonRings(outerRings: [ring], holeRings: [ring]))!);
    expect(feature['geometry']['coordinates'], everyElement(hasLength(4)));
    expect(closeRing([a, b, a]), hasLength(3));
    expect(
        jsonDecode(OverlayGeoJson.ringsFeature([ring, ring])!)['geometry']
            ['type'],
        'MultiPolygon');
    expect(OverlayGeoJson.multiLineStringFeature([]), isNull);
    expect(
        jsonDecode(OverlayGeoJson.multiLineStringFeature([
          [a, b]
        ])!)['geometry']['coordinates'][0][1],
        [1, 0]);
    expect(polygonSignedArea(ring), .5);
    expect(ensureCounterClockwise(ring), same(ring));
    expect(polygonSignedArea(ensureClockwiseRing(ring)), -.5);
  });
  test('split pipeline omits holes only for multiple outer fragments', () {
    const crossing = [
      GeoPoint.fromLatLong(10, 179),
      GeoPoint.fromLatLong(10, -179),
      GeoPoint.fromLatLong(11, -179),
      GeoPoint.fromLatLong(11, 179)
    ];
    final parts = buildPolygonRings(crossing, [ring], geodesic: false);
    expect(parts.outerRings, hasLength(2));
    expect(parts.holeRings, isEmpty);
    expect(buildPolygonRings(ring, [ring], geodesic: false).holeRings,
        hasLength(1));
    expect(splitRingByMeridian([], geodesic: true), isEmpty);
    expect(splitRingByMeridian(ring, geodesic: false).single, same(ring));
  });
  test('drivers reject missing slots, malformed cascades and bad projection',
      () {
    MapDriverConformance.checkCascadeOrder();
    final violation = throwsA(isA<ViolationException>());
    expect(() => MapDriverConformance.checkCascadeOrder([OverlayKind.Marker]),
        violation);
    expect(
        () => MapDriverConformance.checkCascadeOrder(
            [OverlayKind.Polygon, OverlayKind.Circle]),
        violation);
    expect(() => MapDriverConformance.checkOverlaySlots([]), violation);
    expect(
        () => MapDriverConformance.checkProjectionRoundTrip(
            toScreen: (_) => const Offset(0, 0),
            fromScreen: (_) => b,
            samples: [a]),
        violation);
    final registry = MutableMapServiceRegistry()
      ..declareUnsupported(MapCapability.ScreenProjectionSync, ' ');
    expect(() => MapDriverConformance.checkCapabilityDeclarations(registry),
        violation);
  });
  test('batch size, silence and completion flush separately', () async {
    final source = StreamController<int>();
    final batches =
        source.stream.debounceBatch(window: Duration.zero, maxSize: 2);
    final expected = expectLater(
        batches,
        emitsInOrder([
          [1, 2],
          [3],
          [4],
          emitsDone
        ]));
    source
      ..add(1)
      ..add(2)
      ..add(3);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    source.add(4);
    await source.close();
    await expected;
  });
}
