@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/circle/circle_tile_file_storage.dart';
import 'package:flatter_sdk_core/src/circle/circle_tile_geometry.dart';
import 'package:flatter_sdk_core/src/shapetile/shape_tile_storage.dart';
import 'package:flutter_test/flutter_test.dart';

CircleState state(int i, [bool geodesic = true]) => CircleState(
    center: GeoPoint.fromLatLong(42 + i * .00001, -71),
    radiusMeters: 500.0 + i,
    geodesic: geodesic,
    fillColor: Color(0x802563eb),
    strokeColor: Color(0xffff0000),
    strokeWidth: .5);
TileCircle item(int i) => TileCircle.from(state(i, i.isEven))!;

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('mc-geometry-'));
  tearDown(() {
    try {
      expect(dir.listSync(), isEmpty);
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
  test('MCCR v1 exact geometry across block boundaries', () {
    final storage = CircleTileFileStorage.create(
        dir, 1025, (i) => i == 511 ? null : item(i));
    try {
      expect(storage.cacheFile.lengthSync(), 16 + 80 * 1025);
      final bytes = ByteData.sublistView(storage.cacheFile.readAsBytesSync());
      expect(
          [for (int i = 0; i < 4; i++) bytes.getUint32(4 * i, Endian.little)],
          [0x5243434d, 1, 1025, 80]);
      expect(bytes.getUint32(16 + 64, Endian.little), 0x802563eb);
      expect(bytes.getUint32(16 + 76, Endian.little), 3);
      expect(bytes.getUint32(16 + 80 + 76, Endian.little), 1);
      for (final i in [0, 510, 512, 1023, 1024]) {
        expect(storage[i]!.matches(state(i, i.isEven)), isTrue);
        expect(storage.bbox(i), item(i).bbox);
      }
      for (final i in [-1, 511, 1025]) {
        expect(storage[i], isNull);
        expect(storage.bbox(i), isNull);
      }
    } finally {
      storage.release();
    }
  });
  test('48 buffers are reused after eviction', () {
    final records = List.generate(60, item);
    final storage =
        CircleTileFileStorage.create(dir, 60 * 512, (i) => records[i ~/ 512]);
    try {
      for (int i = 0; i < 60; i++) {
        expect(storage[i * 512]!.latitude, records[i].latitude);
      }
      expect(storage[0]!.latitude, 42);
      expect(storage.cachedBytes, 48 * 512 * 80);
      expect(storage.allocatedReadBuffers, 48);
    } finally {
      storage.release();
    }
  });
  test('snapshot updates keep file alive until final release', () {
    final a = CircleTileFileStorage.create(dir, 3, item);
    final b = a.updated([(0, item(40)), (1, null)]);
    expect(a[0]!.radiusMeters, 500);
    expect(a[1], isNotNull);
    final path = a.cacheFile;
    a.release();
    expect(path.existsSync(), isTrue);
    expect(b[0]!.radiusMeters, 540);
    expect(b[1], isNull);
    final read = <int, double?>{};
    b.forEachItem([2, -1, 1, 0], () {}, (k, v) => read[k] = v?.radiusMeters);
    expect(read, {0: 502, 1: null, 2: null, 3: 540});
    b.release();
    expect(path.existsSync(), isFalse);
  });
  test('updates at limit share the file, new slots compact', () {
    final a = CircleTileFileStorage.create(dir, 2100, item);
    final v = item(20);
    final limit = a.updated([for (int i = 0; i < 2048; i++) (i, v)]);
    final b = limit.updated([(0, null), (1, item(30))]);
    expect((b as CircleTileFileStorage).cacheFile.path, a.cacheFile.path);
    expect(limit[0], isNotNull);
    expect(b[0], isNull);
    final c = b.updated([(2048, v), (2049, v), (10, null)]);
    expect((c as CircleTileFileStorage).cacheFile.path,
        isNot(a.cacheFile.path));
    expect(a[0]!.radiusMeters, 500);
    a.release();
    limit.release();
    b.release();
    expect(a.cacheFile.existsSync(), isFalse);
    expect(c[0], isNull);
    expect(c[1]!.radiusMeters, 530);
    expect(c[10], isNull);
    expect(c[2049]!.radiusMeters, 520);
    expect(c[2099]!.radiusMeters, 2599);
    c.release();
  });
  test('cancelled and failed writes remove partial files only', () {
    final a = CircleTileFileStorage.create(dir, 2, item);
    var checks = 0;
    expect(
        () =>
            CircleTileFileStorage.create(dir, 10000, item, checkCancelled: () {
              if (++checks == 2) throw StateError('cancel');
            }),
        throwsStateError);
    expect(
        () => CircleTileFileStorage.create(dir, 10000,
            (i) => i == 513 ? throw StateError('failure') : item(i)),
        throwsStateError);
    expect(dir.listSync().single.path, a.cacheFile.path);
    expect(a[0], isNotNull);
    a.release();
  });
  test('Morton order clusters records without changing logical indices', () {
    final states = List.generate(
        4096,
        (i) => CircleState(
            center: i % 4 == 0
                ? GeoPoint.fromLatLong(42 + i * .000001, -71)
                : GeoPoint.fromLatLong(30.0 + i % 50, -120 + (i % 97) * .5),
            radiusMeters: 100.0 + i));
    final order = StorageOrder.sortedBy(
        states.length,
        (i) => StorageOrder.mortonCellKey(
            states[i].center.latitude, states[i].center.longitude));
    final a = CircleTileFileStorage.create(
        dir, states.length, (i) => TileCircle.from(states[i]),
        order: order);
    final here = List.generate(1024, (i) => i * 4);
    final seen = <int>{};
    a.forEachRecord(here, () {}, (k, b, p, v) {
      seen.add(k);
      expect(b!.getFloat64(p + 16, Endian.little), 100 + here[k]);
    });
    expect(seen, hasLength(1024));
    expect(a.allocatedReadBuffers, lessThanOrEqualTo(3));
    for (int i = 0; i < states.length; i++) {
      expect(a[i]!.matches(states[i]), isTrue);
      expect(a.bbox(i), TileCircle.from(states[i])!.bbox);
    }
    final b = a.updated([for (int i = 0; i < 3000; i++) (i, item(7))]);
    a.release();
    expect(b.storageOrder, same(order));
    for (int i = 0; i < 4096; i++) {
      expect(b[i]!.radiusMeters, i < 3000 ? 507 : 100 + i);
    }
    b.release();
  });
  test('partial reads fail explicitly', () {
    final a = CircleTileFileStorage.create(dir, 2, item);
    a.cacheFile.writeAsBytesSync([1]);
    try {
      expect(() => a[0], throwsA(isA<FileSystemException>()));
    } finally {
      a.release();
    }
  });
}
