import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android numbered rules preserve order and skip missing entries', () {
    final bundle = <String, Object?>{};
    MapViewStateBundle.putAttributionRules(
        bundle,
        [
          const AttributionRule(attribution: 'a', minZoom: 0),
          const AttributionRule(attribution: 'b', maxZoom: 8)
        ],
        key: 'custom');
    expect(bundle['custom'], {
      'count': 2,
      '0': {'attribution': 'a', 'minZoom': 0},
      '1': {'attribution': 'b', 'maxZoom': 8}
    });
    expect(MapViewStateBundle.getAttributionRules(bundle), isEmpty);
    expect(
        MapViewStateBundle.getAttributionRules(bundle, key: 'custom')
            .last
            .maxZoom,
        8);
    expect(
        MapViewStateBundle.attributionRulesFromBundle({
          'count': 4,
          '2': {'attribution': 'b'},
          '1': {},
          '0': {'attribution': 'a'},
          '4': {'attribution': 'out'}
        }).map((v) => v.attribution),
        ['a', 'b']);
  });
  test('camera defaults and fallback padding follow Android', () {
    const fallback = MapPaddings(top: 50);
    final camera =
        MapViewStateBundle.cameraFromBundle(null, fallbackPaddings: fallback);
    expect(camera.paddings, same(fallback));
    expect(
        camera.isZoomSpecified &&
            camera.isBearingSpecified &&
            camera.isTiltSpecified,
        isTrue);
    expect(MapViewStateBundle.cameraToBundle(camera), {
      'latitude': 0,
      'longitude': 0,
      'altitude': 0,
      'zoom': 0,
      'bearing': 0,
      'tilt': 0,
      'paddings': {'top': 50, 'left': 0, 'right': 0, 'bottom': 0}
    });
    expect(
        MapViewStateBundle.cameraFromBundle({
          'paddings': {'left': 12}
        }, fallbackPaddings: fallback)
            .paddings!
            .top,
        0);
  });
  test('missing UI block leaves state alone, absent gestures default to true',
      () {
    expect(MapViewStateBundle.uiSettingsFromBundle(null), isNull);
    final settings =
        MapViewStateBundle.uiSettingsFromBundle({'tiltGesture': false})!;
    expect(
        settings.scrollGesture &&
            settings.zoomGesture &&
            settings.rotateGesture,
        isTrue);
    expect(settings.tiltGesture, isFalse);
    expect(settings.paddings, same(MapPaddings.Zeros));
  });
}
