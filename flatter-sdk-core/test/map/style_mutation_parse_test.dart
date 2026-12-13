import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'compiler JSON preserves each value as JSON text and skips unknown operations',
      () {
    final parsed = StyleMutation.parseList('''
      [
        {"op":"setPaint","layerId":"roads","key":"line-color","value":"#fff","previous":null},
        {"op":"setLayout","layerId":"labels","key":"visibility","value":"none","previous":"visible"},
        {"op":"setFilter","layerId":"roads","value":["==","class","motorway"],"previous":null},
        {"op":"setZoomRange","layerId":"roads","minZoom":5,"maxZoom":null},
        {"op":"addLayer","layerId":"bg","layer":{"id":"bg","type":"background"},"beforeId":"water"},
        {"op":"unknown","layerId":"roads"}
      ]
    ''');
    expect(parsed, const [
      StyleMutation.SetPaint('roads', 'line-color', '"#fff"', 'null'),
      StyleMutation.SetLayout('labels', 'visibility', '"none"', '"visible"'),
      StyleMutation.SetFilter('roads', '["==","class","motorway"]', 'null'),
      StyleMutation.SetZoomRange('roads', 5, null, null, null),
      StyleMutation.AddLayer('bg', '{"id":"bg","type":"background"}', 'water'),
    ]);
  });

  test('invalid documents and malformed entries are ignored', () {
    for (final value in [
      'not json',
      '{}',
      '[{"op":"setPaint"}]',
      '[null, [], {"op":"addLayer","layerId":"bg","layer":"{}"}]'
    ]) {
      expect(StyleMutation.parseList(value), isEmpty);
    }
  });

  test('a new layer is reverted by removal', () {
    const layer = StyleMutation.AddLayer('bg', '{"id":"bg"}', 'water');
    expect(layer.reversed(), const StyleMutation.RemoveLayer('bg'));
    expect(layer.reversed()!.reversed(), isNull);
  });

  test('property mutations round trip through two reversals', () {
    for (final mutation in const [
      StyleMutation.SetPaint('roads', 'line-color', '"#fff"', '"#aaa"'),
      StyleMutation.SetLayout('labels', 'visibility', '"none"', 'null'),
      StyleMutation.SetFilter('roads', '["all"]', 'null'),
      StyleMutation.SetZoomRange('roads', 5, 20, null, 16),
    ]) {
      expect(mutation.reversed()!.reversed(), mutation,
          reason: mutation.target);
    }
  });
}
