import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MarkerManager<Object> manager;
  setUp(() => manager = MarkerManager());

  void put(String id, double latitude, double longitude) =>
      manager.registerEntity(MarkerEntity(
        marker: null,
        state: MarkerState(
            id: id, position: GeoPoint.fromLatLong(latitude, longitude)),
      ));

  test('memory statistics track lazy index creation and clear', () {
    manager = MarkerManager(minMarkerCount: 0);
    for (int i = 0; i < 15; i++) {
      put('id-$i', 0, i.toDouble());
    }
    final before = manager.getMemoryStats();
    expect(before.hasSpatialIndex, isTrue);
    expect(before.spatialIndexInitialized, isFalse);
    expect(before.entityCount, 15);
    expect(before.estimatedMemoryKB, 3);
    manager.findNearestMarker(const GeoPoint.fromLatLong(0, 0));
    final after = manager.getMemoryStats();
    expect(after.spatialIndexInitialized, isTrue);
    expect(after.estimatedMemoryKB, 4);
    manager.clear();
    expect(manager.getMemoryStats().entityCount, 0);
    expect(manager.getMemoryStats().spatialIndexInitialized, isFalse);
  });

  test('bounds query crosses the date line and follows replacement and removal',
      () {
    final bounds = GeoRectBounds(
      southWest: const GeoPoint.fromLatLong(-10, 170),
      northEast: const GeoPoint.fromLatLong(10, -170),
    );
    Iterable<String> search() =>
        manager.findMarkersInBounds(bounds).map((marker) => marker.state.id);
    put('east', 2, 179);
    put('west', -2, -179);
    put('other', 0, 0);
    expect(search(), unorderedEquals(['east', 'west']));
    put('east', 0, 0);
    expect(search(), ['west']);
    manager.removeEntity('west');
    expect(search(), isEmpty);
  });

  test('nearest searches nearby cells and falls back for sparse markers', () {
    put('a', 0, 0);
    put('b', 0, 1);
    expect(
        manager.findNearestMarker(const GeoPoint.fromLatLong(0, .01))?.state.id,
        'a');
    expect(
        manager.findNearestMarker(const GeoPoint.fromLatLong(0, 40))?.state.id,
        'b');
  });

  test('draw order puts the southern and western pins on top', () {
    const origin = GeoPoint.fromLatLong(0, 0);
    const southWest = GeoPoint.fromLatLong(-1, -1);
    const west = GeoPoint.fromLatLong(0, -1);
    expect(MarkerDrawOrder.of(0, southWest),
        greaterThan(MarkerDrawOrder.of(0, origin)));
    expect(MarkerDrawOrder.of(0, west),
        greaterThan(MarkerDrawOrder.of(0, origin)));
    expect(MarkerDrawOrder.of(1, origin),
        greaterThan(MarkerDrawOrder.of(0, southWest)));
  });
}
