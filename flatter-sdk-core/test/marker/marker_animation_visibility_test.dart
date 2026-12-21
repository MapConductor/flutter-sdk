import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// A marker hidden for an overlay animation is shown again when its last
/// animation ends, whatever happened to it meanwhile: a newer animation
/// started (the older one only reports its end), or the state changed and the
/// controller replaced the marker's entity. The renderer below keeps
/// visibility on the entity, as MapLibre's does. android-sdk-core's
/// MarkerAnimationVisibilityTest is the same.

class _Holder extends MapViewHolderInterface<Object, Object> {
  @override
  final map = Object();
  @override
  final mapView = Object();
  @override
  Offset? toScreenOffset(GeoPointInterface position) => const Offset(10, 10);
}

BitmapIcon _bitmap() => BitmapIcon(
  bitmap: Uint8List(4),
  anchor: const Offset(0.5, 1),
  size: const Size(1, 1),
);

class _Icon implements MarkerIconInterface {
  const _Icon();
  @override
  Offset get anchor => const Offset(0.5, 1);
  @override
  Offset get infoAnchor => const Offset(0.5, 0);
  @override
  double get iconSize => 48;
  @override
  double get scale => 1;
  @override
  bool get debug => false;
  @override
  BitmapIcon toBitmapIcon() => _bitmap();
}

class _Renderer extends AbstractMarkerOverlayRenderer<String> {
  @override
  final holder = _Holder();
  @override
  List<String?> onAdd(
    List<MarkerOverlayRendererInterfaceAddParamsInterface> data,
  ) => [for (final item in data) item.state.id];
  @override
  List<String?> onChange(
    List<MarkerOverlayRendererInterfaceChangeParamsInterface<String>> data,
  ) => [for (final item in data) item.current.marker];
  @override
  void onRemove(List<MarkerEntityInterface<String>> data) {}
  @override
  void onPostProcess() {}
  @override
  void setMarkerPosition(
    MarkerEntityInterface<String> markerEntity,
    GeoPoint position,
  ) {}
  @override
  void setMarkerVisible(
    MarkerEntityInterface<String> markerEntity,
    bool visible,
  ) => markerEntity.visible = visible;
  @override
  BitmapIcon animationIcon(MarkerEntityInterface<String> entity) => _bitmap();
}

class _Controller extends AbstractMarkerController<String> {
  _Controller(_Renderer renderer, MarkerManager<String> manager)
    : super(
        renderer: renderer,
        markerManager: manager,
        defaultIcon: const _Icon(),
      );
}

void main() {
  late MarkerAnimationStore store;
  late MarkerManager<String> manager;
  late _Controller controller;
  late MarkerState m;
  late List<String> ends;

  bool? shown() => manager.getEntity('m')?.visible;

  // What the widget layer does with a state that changes.
  Future<void> change(void Function() edit) async {
    edit();
    await controller.update(m);
  }

  // The overlay view of the running animation reaches its end.
  Future<void> finishRunning() async {
    store.entries.single.onFinished();
    await controller.update(m);
  }

  setUp(() async {
    store = MarkerAnimationStore();
    manager = MarkerManager<String>();
    final renderer = _Renderer()..animationOverlayHost = store;
    controller = _Controller(renderer, manager);
    ends = [];
    m = MarkerState(
      id: 'm',
      position: const GeoPoint.fromLatLong(35, 139),
      onAnimateEnd: (_) => ends.add('end'),
    );
    await controller.add([m]);
  });

  test('one animation hides the marker and shows it at its end', () async {
    await change(() => m.animate(MarkerAnimation.Bounce));
    expect(shown(), isFalse);
    await finishRunning();
    expect(shown(), isTrue);
    expect(m.getAnimation(), isNull);
    expect(ends, ['end']);
  });

  test('a newer animation keeps it hidden, and its end shows it', () async {
    await change(() => m.animate(MarkerAnimation.Bounce));
    await change(() => m.animate(MarkerAnimation.Drop));
    expect(shown(), isFalse);
    expect(m.getAnimation(), MarkerAnimation.Drop);
    await finishRunning();
    expect(shown(), isTrue);
    expect(m.getAnimation(), isNull);
    expect(ends, ['end', 'end']);
  });

  test('a change during the animation does not leave it hidden', () async {
    await change(() => m.animate(MarkerAnimation.Bounce));
    await change(
      () => m.position = const GeoPoint.fromLatLong(35.001, 139.001),
    );
    expect(shown(), isFalse);
    await finishRunning();
    expect(shown(), isTrue);
  });
}
