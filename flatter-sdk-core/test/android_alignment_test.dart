import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _Holder extends MapViewHolderInterface<Object, Object> {
  @override
  final mapView = Object();
  @override
  final map = Object();
  @override
  Offset? toScreenOffset(GeoPointInterface position) => null;
}

class _Map extends BaseMapViewController {
  @override
  final holder = _Holder();

  @override
  void moveCamera(MapCameraPosition position) {}
  @override
  void animateCamera(MapCameraPosition position, int duration) {}
  @override
  void fitBounds(GeoRectBounds bounds, int padding) {}
}

void main() {
  group('BaseMapViewController camera restriction', () {
    final bounds = GeoRectBounds(
      southWest: const GeoPoint.fromLatLong(35, 139),
      northEast: const GeoPoint.fromLatLong(36, 140),
    );

    test('no restriction corrects nothing', () {
      final map = _Map();
      expect(map.hasCameraRestriction(), isFalse);
      expect(
          map.cameraRestrictionCorrection(MapCameraPosition(
              position: const GeoPoint.fromLatLong(0, 0), zoom: 1)),
          isNull);
      map.setCameraRestriction(CameraRestriction.None);
      expect(map.hasCameraRestriction(), isFalse);
    });

    test('clamps target and zoom, ignores differences below epsilon', () {
      final map = _Map()
        ..setCameraRestriction(
            CameraRestriction(bounds: bounds, minZoom: 5, maxZoom: 10));
      expect(map.hasCameraRestriction(), isTrue);
      final corrected = map.cameraRestrictionCorrection(MapCameraPosition(
          position: const GeoPoint.fromLatLong(40, 130), zoom: 2))!;
      expect(corrected.position.latitude, 36);
      expect(corrected.position.longitude, 139);
      expect(corrected.zoom, 5);
      expect(
          map.cameraRestrictionCorrection(MapCameraPosition(
              position: const GeoPoint.fromLatLong(35.5, 139.5),
              zoom: 10.0005)),
          isNull);
      expect(
          map.cameraRestrictionCorrection(MapCameraPosition(
              position: const GeoPoint.fromLatLong(35.5, 139.5), zoom: 11))!
              .zoom,
          10);
    });
  });

  group('icon equality follows Kotlin data-class semantics', () {
    test('default icons with the same properties are equal', () {
      final a = ColorDefaultIcon(label: 'A', pixelRatio: 1);
      final b = ColorDefaultIcon(label: 'A', pixelRatio: 1);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(ColorDefaultIcon(label: 'B', pixelRatio: 1)));
      expect(a.toString(), startsWith('ColorDefaultIcon(baseProperties='));
      final image = Uint8List.fromList(transparentTilePng);
      expect(
          ImageDefaultIcon(backgroundImage: image, pixelRatio: 1),
          ImageDefaultIcon(
              backgroundImage: Uint8List.fromList(transparentTilePng),
              pixelRatio: 1));
    });

    test('equal icons give markers the same generated id', () {
      const p = GeoPoint.fromLatLong(35, 139);
      expect(
          MarkerState(position: p, icon: ColorDefaultIcon(pixelRatio: 1)).id,
          MarkerState(position: p, icon: ColorDefaultIcon(pixelRatio: 1)).id);
    });

    test('copy keeps what the Kotlin copy cannot change', () {
      final icon = ColorDefaultIcon(
          infoAnchor: const Offset(.25, .75), pixelRatio: 1);
      expect(icon.copy(scale: 2).requestedInfoAnchor, const Offset(.25, .75));
    });
  });

  test('MarkerTileRasterLayerCallback forwards to its function', () async {
    final seen = <RasterLayerState?>[];
    final callback = MarkerTileRasterLayerCallback((state) async {
      seen.add(state);
    });
    await callback.onRasterLayerUpdate(null);
    expect(seen, [null]);
  });

  test('MarkerGrid.columnWalk returns start and count', () {
    final (start, count) = MarkerGrid.columnWalk(-180, 360, 0);
    expect(start, 0);
    expect(count, greaterThan(0));
  });

  test('MapCameraPosition.from keeps a MapCameraPosition as is', () {
    final camera =
        MapCameraPosition(position: const GeoPoint.fromLatLong(1, 2), zoom: 3);
    expect(identical(MapCameraPosition.from(camera), camera), isTrue);
  });
}
