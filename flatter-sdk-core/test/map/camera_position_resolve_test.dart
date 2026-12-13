import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tokyo = GeoPoint.fromLatLong(35.6812, 139.7671),
      osaka = GeoPoint.fromLatLong(34.7025, 135.4959);
  final current =
      MapCameraPosition(position: tokyo, zoom: 12, bearing: 30, tilt: 45);
  final target = MapCameraPosition(position: osaka);
  (double, double, double) zbt(MapCameraPosition p) =>
      (p.zoom, p.bearing, p.tilt);
  test('position only keeps all other properties', () {
    final result = target.resolvedOnto(current);
    expect(result.position, osaka);
    expect(zbt(result), (12, 30, 45));
  });
  test(
      'explicit zero is honoured',
      () => expect(
          zbt(target.copy(zoom: 0, bearing: 0, tilt: 0).resolvedOnto(current)),
          (0, 0, 0)));
  test('each property is inherited independently', () {
    expect(zbt(target.copy(zoom: 0).resolvedOnto(current)), (0, 30, 45));
    expect(zbt(target.copy(bearing: 0).resolvedOnto(current)), (12, 0, 45));
    expect(zbt(target.copy(tilt: 0).resolvedOnto(current)), (12, 30, 0));
  });
  test('unset reads as zero before resolving', () {
    expect(zbt(target), (0, 0, 0));
    expect(
        target.isZoomSpecified ||
            target.isBearingSpecified ||
            target.isTiltSpecified,
        isFalse);
    expect(MapCameraPosition.Default.isZoomSpecified, isTrue);
  });
  test('copy keeps unspecified unless given', () {
    expect(target.copy(position: tokyo).isZoomSpecified, isFalse);
    expect(target.copy(zoom: 0).isZoomSpecified, isTrue);
    expect(target.copy(zoom: 0).isBearingSpecified, isFalse);
  });
  test('map view state merges unset properties', () {
    final state = _TestState(current);
    state.moveCameraTo(target.copy(bearing: 0));
    expect(zbt(state.cameraPosition), (12, 0, 45));
    state.moveCameraTo(target.copy(zoom: 0));
    expect(state.cameraPosition.zoom, 0);
  });

  test(
      'Camera resolution preserves explicit zeros and inherits unset padding sides',
      () {
    const origin = GeoPoint.fromLatLong(0, 0);
    final target = MapCameraPosition(
        position: origin, zoom: 0, paddings: MapPaddings(top: 0));
    final current = MapCameraPosition(
        position: origin,
        zoom: 8,
        tilt: 45,
        paddings: MapPaddings(top: 20, left: 30, bottom: 40, right: 50));
    final copied = target.copy();
    expect(copied.isTiltSpecified, isFalse);
    final resolved = copied.resolvedOnto(current);
    expect(resolved.zoom, 0);
    expect(resolved.tilt, 45);
    expect(resolved.paddings!.top, 0);
    expect(resolved.paddings!.left, 30);
    expect((resolved.paddings! as MapPaddings).isFullySpecified, isTrue);
  });
}

class _TestState extends MapViewState<String> {
  _TestState(MapCameraPosition initial) : super(initialCameraPosition: initial);
  @override
  String get id => 'test';
  @override
  String mapDesignType = 'design';
}
