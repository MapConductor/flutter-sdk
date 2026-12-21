import 'dart:typed_data';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _View extends MapViewHolderInterface<Object, Object> {
  @override
  final map = Object();
  @override
  final mapView = Object();
  @override
  Offset toScreenOffset(GeoPointInterface position) =>
      const Offset(30, 99);
  @override
  GeoPoint fromScreenOffsetSync(Offset point) {
    expect(point.dx, 30);
    expect(point.dy, 0);
    return const GeoPoint.fromLatLong(50, 35);
  }
}

class _Host implements MarkerAnimationOverlayHost {
  late MarkerAnimationOverlayEntry entry;
  final cancelled = <String>[];
  @override
  void start(MarkerAnimationOverlayEntry entry) => this.entry = entry;
  @override
  void cancel(String id) => cancelled.add(id);
}

class _Renderer extends AbstractMarkerOverlayRenderer<String> {
  @override
  final holder = _View();
  final positions = <GeoPoint>[];
  final events = <String>[];
  @override
  List<String?> onAdd(List<MarkerOverlayRendererInterfaceAddParamsInterface> data) => [];
  @override
  List<String?> onChange(List<MarkerOverlayRendererInterfaceChangeParamsInterface<String>> data) => [];
  @override
  void onRemove(List<MarkerEntityInterface<String>> data) {}
  @override
  void onPostProcess() {}
  @override
  void setMarkerPosition(
          MarkerEntityInterface<String> markerEntity, GeoPoint position) =>
      positions.add(position);
  @override
  void setMarkerVisible(
      MarkerEntityInterface<String> markerEntity, bool visible) {
    markerEntity.visible = visible;
    events.add(visible ? 'show' : 'hide');
  }

  @override
  BitmapIcon animationIcon(MarkerEntityInterface<String> entity) => BitmapIcon(
      bitmap: Uint8List(4),
      anchor: const Offset(0, 0),
      size: const Size(1, 1));
}

void main() {
  const target = GeoPoint.fromLatLong(20, 10);
  late _Renderer r;
  late MarkerEntity<String> entity;
  setUp(() {
    r = _Renderer();
    r.animateStartListener = (_) => r.events.add('start');
    r.animateEndListener = (_) => r.events.add('end');
    entity = MarkerEntity(
        marker: 'pin',
        state: MarkerState(
            id: 'pin', position: target, animation: MarkerAnimation.Drop));
  });
  test('overlay hides the marker until the current animation finishes',
      () async {
    final host = _Host();
    r.animationOverlayHost = host;
    await r.onAnimate(entity);
    final first = host.entry;
    expect(first.durationMillis, 300);
    expect(entity.visible, isFalse);
    entity.state.animate(MarkerAnimation.Bounce);
    await r.onAnimate(entity);
    // The replaced run is finished by the host (not cancelled); it only
    // reports its end.
    first.onFinished();
    first.onFinished();
    expect(host.cancelled, isEmpty);
    expect(host.entry.durationMillis, 2000);
    expect(entity.visible, isFalse);
    host.entry.onFinished();
    host.entry.onFinished();
    expect(entity.visible, isTrue);
    expect(entity.state.getAnimation(), isNull);
    expect(r.events,
        ['hide', 'start', 'hide', 'start', 'end', 'show', 'end']);
  });
  test('disposing cancels the host and ignores late callbacks', () async {
    final host = _Host();
    r.animationOverlayHost = host;
    await r.onAnimate(entity);
    r.disposeAnimations();
    host.entry.onFinished();
    expect(host.cancelled, ['pin']);
    expect(r.events, ['hide', 'start']);
  });
  for (final animation in MarkerAnimation.values) {
    test('$animation projects from the screen top and lands at target',
        () async {
      entity.state.animate(animation);
      if (animation == MarkerAnimation.Drop) {
        await r.animateMarkerDrop(entity, 32);
      } else {
        await r.animateMarkerBounce(entity, 32);
      }
      expect(r.positions.first.latitude, greaterThan(target.latitude));
      expect(r.positions.last, target);
      expect(entity.state.getAnimation(), isNull);
      expect(r.events, ['start', 'end']);
    });
  }
  test('zoom units and missing animation', () async {
    expect(r.zoomToMetersPerPixel(2, 256), r.zoomToMetersPerPixel(1, 512));
    entity.state.animate(null);
    await expectLater(r.onAnimate(entity), throwsArgumentError);
  });
}
