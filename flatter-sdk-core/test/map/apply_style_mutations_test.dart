import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordingStyleTarget extends StyleMutationTarget {
  @override
  bool isReady = true;
  final layers = {'roads', 'labels'};
  final calls = <String>[];
  String? refuseProperty;

  @override
  bool hasLayer(String layerId) => layers.contains(layerId);

  @override
  void setPaint(String layerId, String key, String valueJson) {
    if (key == refuseProperty) throw StateError(key);
    calls.add('paint $layerId $key=$valueJson');
  }

  @override
  void setLayout(String layerId, String key, String valueJson) =>
      calls.add('layout $layerId $key=$valueJson');
  @override
  void setFilter(String layerId, String filterJson) =>
      calls.add('filter $layerId=$filterJson');
  @override
  void setZoomRange(String layerId, double minZoom, double maxZoom) =>
      calls.add('zoom $layerId=$minZoom..$maxZoom');
  @override
  void addLayer(String layerId, String layerJson, String? beforeId) =>
      calls.add('add $layerId $layerJson before=$beforeId');
  @override
  void removeLayer(String layerId) {
    layers.remove(layerId);
    calls.add('remove $layerId');
  }
}

void main() {
  late RecordingStyleTarget target;
  setUp(() => target = RecordingStyleTarget());
  const paint =
      StyleMutation.SetPaint('roads', 'line-color', '"#fff"', '"#888"');
  const layout =
      StyleMutation.SetLayout('labels', 'visibility', '"none"', 'null');
  const missing =
      StyleMutation.SetPaint('gone', 'line-color', '"#fff"', 'null');

  test('paint, layout and filters retain their JSON representation', () {
    expect(
        applyStyleMutations(target, const [
          paint,
          layout,
          StyleMutation.SetFilter('roads', '["all"]', 'null')
        ]),
        isEmpty);
    expect(target.calls, [
      'paint roads line-color="#fff"',
      'layout labels visibility="none"',
      'filter roads=["all"]'
    ]);
  });

  test('zoom range fills both defaults', () {
    expect(
        applyStyleMutations(target, const [
          StyleMutation.SetZoomRange('roads', 5, null, null, null),
          StyleMutation.SetZoomRange('roads', null, 20, null, null),
        ]),
        isEmpty);
    expect(target.calls, ['zoom roads=5.0..24.0', 'zoom roads=0.0..20.0']);
  });

  test('missing layers are reported and other changes continue', () {
    expect(applyStyleMutations(target, const [missing, paint]), [missing]);
    expect(target.calls, ['paint roads line-color="#fff"']);
  });

  test('a rejected property does not prevent later mutations', () {
    target.refuseProperty = 'line-color';
    expect(applyStyleMutations(target, const [paint, layout]), [paint]);
    expect(target.calls, ['layout labels visibility="none"']);
  });

  test('adds and removes go directly to the provider', () {
    expect(
        applyStyleMutations(target, const [
          StyleMutation.AddLayer(
              'bg', '{"id":"bg","type":"background"}', 'roads'),
          StyleMutation.RemoveLayer('roads'),
        ]),
        isEmpty);
    expect(target.calls, [
      'add bg {"id":"bg","type":"background"} before=roads',
      'remove roads'
    ]);
  });

  test('provider handles an already present add and an absent remove', () {
    expect(
        applyStyleMutations(target, const [
          StyleMutation.AddLayer('roads', '{"id":"roads"}', null),
          StyleMutation.RemoveLayer('gone'),
        ]),
        isEmpty);
    expect(
        target.calls, ['add roads {"id":"roads"} before=null', 'remove gone']);
  });

  test('not ready defers all mutations without reporting failure', () {
    target.isReady = false;
    expect(applyStyleMutations(target, const [paint, missing]), isEmpty);
    expect(target.calls, isEmpty);
  });

  test('ready renderer resumes reporting missing layers', () {
    target.isReady = false;
    expect(applyStyleMutations(target, const [missing]), isEmpty);
    target.isReady = true;
    expect(applyStyleMutations(target, const [missing]), [missing]);
  });
}
