import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

const tap = GeoPoint.fromLatLong(1, 2);
const onLine = GeoPoint.fromLatLong(1, 1.9);

class _Slot extends SlottedOverlayController<Object?, Object?> {
  _Slot(this.kind, this.events,
      {this.hit = true, this.name, this.clicked = tap});
  @override
  final OverlayKind kind;
  final List<String> events;
  final bool hit;
  final String? name;
  final GeoPoint clicked;

  String get label => name ?? kind.name;
  @override
  int get zIndex => OverlayStacking.band(kind);
  @override
  Future<void> add(List<Object?> data) async {}
  @override
  Future<void> update(Object? state) async {}
  @override
  Future<void> clear() async {}
  @override
  Object? find(GeoPointInterface position) => null;
  @override
  void destroy() {}
  @override
  OverlayHit? resolveTap(GeoPointInterface position) {
    events.add('probe:$label');
    return hit
        ? OverlayHit(kind, clicked, () => events.add('dispatch:$label'))
        : null;
  }
}

void main() {
  test('canonical hit order is independent of controller registration order',
      () {
    final events = <String>[];
    final result = OverlayHitResolver.resolve([
      _Slot(OverlayKind.Polygon, events),
      _Slot(OverlayKind.Polyline, events),
      _Slot(OverlayKind.GroundImage, events),
      _Slot(OverlayKind.Circle, events),
    ], tap);
    expect(result!.kind, OverlayKind.Circle);
    expect(events, ['probe:Circle']);
    result.dispatch();
    expect(events, ['probe:Circle', 'dispatch:Circle']);
  });

  test('resolver uses registration order inside a slot and stops at first hit',
      () {
    final events = <String>[];
    final result = OverlayHitResolver.resolve([
      _Slot(OverlayKind.Polygon, events),
      _Slot(OverlayKind.Circle, events, hit: false, name: 'first'),
      _Slot(OverlayKind.Circle, events, name: 'second'),
      _Slot(OverlayKind.Circle, events, name: 'third'),
    ], tap);
    expect(result!.kind, OverlayKind.Circle);
    expect(events, ['probe:first', 'probe:second']);
  });

  test('polyline keeps its closest point and custom order is honoured', () {
    final events = <String>[];
    final result = OverlayHitResolver.resolve(
        [
          _Slot(OverlayKind.Circle, events),
          _Slot(OverlayKind.Polyline, events, clicked: onLine),
        ],
        tap,
        order: [OverlayKind.Polyline, OverlayKind.Circle]);
    expect(result!.clicked, same(onLine));
    expect(events, ['probe:Polyline']);
  });

  test('a miss does not dispatch or stop the cascade early', () {
    final events = <String>[];
    final result = OverlayHitResolver.resolve([
      _Slot(OverlayKind.Polygon, events, hit: false),
      _Slot(OverlayKind.Circle, events, hit: false),
    ], tap);
    expect(result, isNull);
    expect(events, ['probe:Circle', 'probe:Polygon']);
  });
}
