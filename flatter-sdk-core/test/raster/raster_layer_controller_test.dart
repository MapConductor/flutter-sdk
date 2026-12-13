import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _Renderer extends RasterLayerOverlayRendererInterface<String> {
  final events = <String>[];

  @override
  List<String?> onAdd(List<RasterLayerOverlayRendererInterfaceAddParamsInterface> data) {
    events.addAll(
        data.map((params) => 'add:${params.state.id}:${params.state.opacity}'));
    return data.map((params) => params.state.id).toList();
  }

  @override
  List<String?> onChange(List<RasterLayerOverlayRendererInterfaceChangeParamsInterface<String>> data) {
    events.addAll(data.map((params) =>
        'change:${params.prev.state.opacity}:${params.current.state.opacity}'));
    return data.map((params) => params.current.layer).toList();
  }

  @override
  void onRemove(List<RasterLayerEntityInterface<String>> data) {
    events.addAll(data.map((entity) => 'remove:${entity.state.id}'));
  }

  @override
  void onPostProcess() {}
}

void main() {
  const source = RasterLayerSource.UrlTemplate(
      template: 'https://example.invalid/{z}/{x}/{y}.png');
  late _Renderer renderer;
  late RasterLayerController<String> controller;

  setUp(() {
    renderer = _Renderer();
    controller = RasterLayerController(
        rasterLayerManager: RasterLayerManager(), renderer: renderer);
  });
  tearDown(() => controller.destroy());

  test('mounted layers survive composition of application layers', () async {
    final mounted = RasterLayerState(source: source, id: 'mounted');
    final declared = RasterLayerState(source: source, id: 'declared');
    await controller.upsert(mounted);
    await controller.add([declared]);
    await controller.add([]);
    expect(controller.has('mounted'), isTrue);
    expect(controller.has('declared'), isFalse);
    expect(renderer.events,
        ['add:mounted:1.0', 'add:declared:1.0', 'remove:declared']);
    await controller.removeById('mounted');
    expect(controller.has('mounted'), isFalse);
  });

  test(
      'update retains the previous snapshot and style reapply uses the new state',
      () async {
    final state = RasterLayerState(source: source, id: 'raster');
    await controller.add([state]);
    state.opacity = 0.5;
    await controller.update(state);
    await controller.reapplyStyle();
    expect(renderer.events,
        ['add:raster:1.0', 'change:1.0:0.5', 'add:raster:0.5']);
  });
}
