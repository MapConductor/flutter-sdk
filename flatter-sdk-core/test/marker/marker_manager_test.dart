import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const center = GeoPoint.fromLatLong(35, 139);
  final bounds = GeoRectBounds(
      southWest: const GeoPoint.fromLatLong(34, 138),
      northEast: const GeoPoint.fromLatLong(36, 140));
  MarkerEntity<int> entity(int i, [GeoPoint p = center]) =>
      MarkerEntity(marker: i, state: MarkerState(id: '$i', position: p));
  test('default threshold scans 2000 entries and indexes the 2001st', () {
    final manager = MarkerManager<int>.defaultManager();
    for (int i = 0; i < 2000; i++) {
      manager.registerEntity(entity(i));
    }
    expect(manager.findNearest(center)!.marker, 0);
    expect(manager.findMarkersInBounds(bounds, .1), hasLength(2000));
    expect(manager.getMemoryStats().spatialIndexInitialized, isFalse);
    manager.registerEntity(entity(2000));
    expect(manager.findMarkersInBounds(bounds, .1), hasLength(1));
    expect(manager.getMemoryStats().spatialIndexInitialized, isTrue);
    manager.removeEntity('2000');
    expect(manager.findMarkersInBounds(bounds, .1), hasLength(2000));
  });
  test(
      'updated positions replace existing grid entries and preserve total count',
      () {
    final manager = MarkerManager<int>(minMarkerCount: 0);
    manager.registerEntity(entity(1));
    expect(manager.findMarkersInBounds(bounds), hasLength(1));
    manager.updateEntity(entity(1, const GeoPoint.fromLatLong(0, 0)));
    expect(manager.findMarkersInBounds(bounds), isEmpty);
    expect(manager.findMarkersInBounds(GeoRectBounds()), isEmpty);
    expect(manager.allEntities(), hasLength(1));
  });
  test('destroy clears the index and ignores delayed operations', () {
    final manager = MarkerManager<int>(minMarkerCount: 0);
    manager.registerEntity(entity(1));
    manager.findNearest(center);
    manager.destroy();
    manager.destroy();
    manager.registerEntity(entity(2));
    manager.updateEntity(entity(3));
    expect(manager.findNearest(center), isNull);
    expect(manager.findMarkersInBounds(bounds), isEmpty);
    expect(manager.getMemoryStats().estimatedMemoryKB, 0);
    expect(manager.allEntities(), isEmpty);
  });
  test('meters per pixel includes requested distance and tile size', () {
    final manager = MarkerManager<int>();
    const origin = GeoPoint.fromLatLong(0, 0);
    expect(manager.metersPerPixel(origin, 0, 256),
        closeTo(40075016.68557849, .00001));
    expect(manager.metersPerPixel(origin, 1, 512, tileSize: 512),
        closeTo(20037508.34278924, .00001));
  });
}
