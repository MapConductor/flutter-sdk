import 'package:flatter_for_googlemaps/flatter_for_googlemaps.dart';
import 'package:flatter_for_googlemaps/src/adaptive_interpolation.dart';
import 'package:flatter_for_googlemaps/src/google_map_z_index.dart';
import 'package:flatter_for_googlemaps/src/raster/google_map_raster_layer_overlay_renderer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

RasterLayerState _layer(String id, {int zIndex = 0}) => RasterLayerState(
  id: id,
  zIndex: zIndex,
  source: RasterLayerSource.UrlTemplate(template: 'https://t/{z}/{x}/{y}.png'),
);

void main() {
  test('z-index keeps the band order and the app order within a band', () {
    final bands = [
      for (final kind in OverlayStacking.BOTTOM_TO_TOP) googleZIndex(kind, 0),
    ];
    expect(bands, orderedEquals([...bands]..sort()));
    expect(
      googleZIndex(OverlayKind.Polygon, 1),
      greaterThan(googleZIndex(OverlayKind.Polygon, 0)),
    );
    expect(
      googleZIndex(OverlayKind.Polygon, 1000000),
      lessThan(googleZIndex(OverlayKind.Circle, INT_MIN_VALUE)),
    );
  });

  test('tile layers sit at the bottom of their band', () {
    int z(String id) =>
        GoogleMapRasterLayerOverlayRenderer.resolveOverlayZIndex(_layer(id));
    expect(z('app'), lessThan(googleZIndex(OverlayKind.GroundImage, 0)));
    expect(
      z(POLYGON_TILE_LAYER_ID),
      greaterThan(googleZIndex(OverlayKind.GroundImage, 0)),
    );
    expect(
      z(POLYGON_TILE_LAYER_ID),
      lessThan(googleZIndex(OverlayKind.Polygon, 0)),
    );
    expect(
      z(CIRCLE_TILE_LAYER_ID),
      lessThan(googleZIndex(OverlayKind.Circle, 0)),
    );
    expect(
      z(POLYLINE_TILE_LAYER_ID),
      lessThan(googleZIndex(OverlayKind.Polyline, 0)),
    );
    expect(
      z('marker-tiles'),
      greaterThan(googleZIndex(OverlayKind.Polyline, 1 << 30)),
    );
  });

  test('adaptive interpolation segment length follows the zoom', () {
    final atZoom16 = AdaptiveInterpolation.maxSegmentLengthMeters(
      zoom: 16,
      latitude: 0,
    );
    expect(atZoom16, closeTo(955.4, 1));
    expect(
      AdaptiveInterpolation.maxSegmentLengthMeters(zoom: 22, latitude: 0),
      AdaptiveInterpolation.MIN_SEGMENT_LENGTH_METERS,
    );
    expect(
      AdaptiveInterpolation.maxSegmentLengthMeters(zoom: 0, latitude: 0),
      AdaptiveInterpolation.MAX_SEGMENT_LENGTH_METERS,
    );
    const a = [GeoPoint.fromLatLong(1, 2), GeoPoint.fromLatLong(3, 4)];
    const b = [GeoPoint.fromLatLong(1, 2), GeoPoint.fromLatLong(3, 4.000001)];
    expect(
      AdaptiveInterpolation.pointsHash(a),
      AdaptiveInterpolation.pointsHash([...a]),
    );
    expect(
      AdaptiveInterpolation.pointsHash(a),
      isNot(AdaptiveInterpolation.pointsHash(b)),
    );
  });

  test('screen coordinates are physical pixels only on Android', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(GoogleMapPlatformMap.screenScaleFor(2.75), 2.75);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(GoogleMapPlatformMap.screenScaleFor(2), 1);
    debugDefaultTargetPlatformOverride = null;
  });

  test('the object store sends one batch of changes per microtask', () async {
    final sent = <(Set<gm.Marker>, Set<gm.Marker>)>[];
    final store = GoogleMapObjectStore<gm.Marker>(
      (previous, current) async => sent.add((previous, current)),
      isDisposed: () => false,
    );
    const a = gm.Marker(markerId: gm.MarkerId('a'));
    const b = gm.Marker(markerId: gm.MarkerId('b'));
    store.put(a);
    store.put(b);
    await store.flush();
    expect(sent.single.$1, isEmpty);
    expect(sent.single.$2, {a, b});
    final moved = a.copyWith(positionParam: const gm.LatLng(1, 1));
    store.put(moved);
    store.remove(b.markerId);
    await Future<void>.delayed(Duration.zero);
    await store.flush();
    expect(sent.length, 2);
    final updates = gm.MarkerUpdates.from(sent[1].$1, sent[1].$2);
    expect(updates.markersToChange, {moved});
    expect(updates.markerIdsToRemove, {b.markerId});
    expect(store.ids.toList(), [a.markerId]);
  });
}
