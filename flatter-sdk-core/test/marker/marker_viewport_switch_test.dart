import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MarkerViewportSwitchMode decide(MarkerViewportSwitchMode mode, int count,
          {double zoom = 16, MarkerViewportPolicy? policy}) =>
      MarkerViewportSwitch.decide(
          current: mode,
          policy: policy ?? MarkerViewportPolicy.Default,
          zoom: zoom,
          nearCount: count);

  test('tile mode promotes at the inclusive native limit', () {
    expect(decide(MarkerViewportSwitchMode.Tile, 0), MarkerViewportSwitchMode.Native);
    expect(decide(MarkerViewportSwitchMode.Tile, 500), MarkerViewportSwitchMode.Native);
    expect(decide(MarkerViewportSwitchMode.Tile, 501), MarkerViewportSwitchMode.Tile);
  });

  test('native mode demotes at the inclusive tile limit', () {
    expect(decide(MarkerViewportSwitchMode.Native, 599), MarkerViewportSwitchMode.Native);
    expect(decide(MarkerViewportSwitchMode.Native, 600), MarkerViewportSwitchMode.Tile);
  });

  test('hysteresis preserves the mode between thresholds', () {
    for (var count = 501; count <= 599; count++) {
      for (final mode in MarkerViewportSwitchMode.values) {
        expect(decide(mode, count), mode, reason: 'count=$count');
      }
    }
  });

  test('minimum zoom and disabled policy force tiles', () {
    final policy = MarkerViewportPolicy(minZoom: 12);
    for (final mode in MarkerViewportSwitchMode.values) {
      expect(
          decide(mode, 0, zoom: 11.9, policy: policy), MarkerViewportSwitchMode.Tile);
      expect(decide(mode, 0, policy: MarkerViewportPolicy.Disabled),
          MarkerViewportSwitchMode.Tile);
    }
    expect(decide(MarkerViewportSwitchMode.Tile, 0, zoom: 12, policy: policy),
        MarkerViewportSwitchMode.Native);
    expect(MarkerTilingOptions.Default.viewport.enabled, isFalse);
  });

  test('policy requires distinct thresholds in ascending order', () {
    for (final invalid in [499, 500]) {
      expect(() => MarkerViewportPolicy(tileMinCount: invalid),
          throwsArgumentError);
    }
    final policy = MarkerViewportPolicy.Default;
    expect(policy.nativeMaxCount, 500);
    expect(policy.tileMinCount, greaterThan(policy.nativeMaxCount));
  });

  test('draw-order tracker emits the last settled native heading', () async {
    final frames = <MarkerDrawOrderFrame>[];
    final tracker =
        MarkerDrawOrderTracker(settle: Duration.zero, onChanged: frames.add);
    addTearDown(tracker.dispose);
    final origin = const GeoPoint.fromLatLong(0, 0);
    tracker.onCameraChanged(MapCameraPosition(position: origin, bearing: 10));
    tracker.onCameraChanged(MapCameraPosition(position: origin, bearing: 20));
    await Future<void>.delayed(Duration.zero);
    expect(frames.single.headingDegrees, 340);
    tracker.onCameraChanged(MapCameraPosition(position: origin, bearing: 20.1));
    await Future<void>.delayed(Duration.zero);
    expect(frames, hasLength(1));
  });
}
