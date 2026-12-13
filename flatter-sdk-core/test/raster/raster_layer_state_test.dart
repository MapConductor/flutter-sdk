import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source = RasterLayerSource.UrlTemplate(
      template: 'https://tiles.example:8443/{z}/{x}/{y}.png');
  test('raster copy preserves its ID and accepts explicit null headers', () {
    final layer = RasterLayerState(
        source: source, id: 'layer', extraHeaders: {'X-Test': 'a'});
    expect(layer.copy(opacity: 0.5).id, 'layer');
    expect(layer.copy(extraHeaders: null).extraHeaders, isNull);
    expect(layer.copy(id: null).id,
        RasterLayerState(source: source, extraHeaders: {'X-Test': 'a'}).id);
    var notifications = 0;
    layer.mutations.listen(() => notifications++);
    layer.extraHeaders = {'X-Test': 'a'};
    layer.extraHeaders = {'X-Test': 'b'};
    expect(notifications, 1);
  });

  test('raster headers are restricted to the destination and first owner wins',
      () {
    final rules = RasterHeaderRuleSet();
    final ownerA = Object();
    final ownerB = Object();
    rules.setRules(
        RasterHeaderRuleSet.makeRules(
            [RasterLayerState(source: source, userAgent: 'first')]),
        ownerA);
    rules.setRules(
        RasterHeaderRuleSet.makeRules(
            [RasterLayerState(source: source, userAgent: 'second')]),
        ownerB);
    expect(rules.headersFor('https://tiles.example:8443/0/0/0.png')!.userAgent,
        'first');
    expect(rules.headersFor('https://tiles.example/0/0/0.png'), isNull);
    expect(rules.headersFor('https://other.example:8443/0/0/0.png'), isNull);
    rules.removeRules(ownerA);
    expect(rules.headersFor('https://tiles.example:8443/0/0/0.png')!.userAgent,
        'second');
    rules.removeRules(ownerB);
    expect(rules.isEmpty, isTrue);
  });

  test('attribution follows layer visibility, tile zoom and deduplication', () {
    final camera = MapCameraPosition(
        position: const GeoPoint.fromLatLong(0, 0), zoom: 10.8);
    final raster = RasterLayerState(
        source: const RasterLayerSource.UrlTemplate(
      template: 'https://tiles.example/{z}/{x}/{y}.png',
      minZoom: 10,
      maxZoom: 10,
      attributionRules: [
        AttributionRule(attribution: ' base '),
        AttributionRule(attribution: 'tiles')
      ],
    ));
    const design = [AttributionRule(attribution: 'base')];
    expect(resolveMapAttributions(design, [raster], camera), ['base', 'tiles']);
    raster.visible = false;
    expect(resolveMapAttributions(design, [raster], camera), ['base']);
  });
}
