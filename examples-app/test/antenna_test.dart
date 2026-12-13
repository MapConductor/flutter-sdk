import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mapconductor_examples/antenna.dart';
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('full OpenCellID dataset and carrier masks', () async {
    final bytes = await rootBundle.load('assets/antennas/us-antennas.bin');
    final index = AntennaIndex(bytes);
    expect(index.counts, [199569, 372599, 147164, 4468]);
    expect(index.find(0, 0, 1, 1, 15).length, 723800);
    expect(index.find(0, 0, 1, 1, 14).length, 524231);
    final point = GeoPoint.fromLatLong(
      bytes.getInt32(8, Endian.little) / 1e5,
      bytes.getInt32(12, Endian.little) / 1e5,
    );
    expect(index.pick(point, 15), isNotNull);
    expect(index.pick(point, 0), isNull);
  });
  test('500 m circle hit testing and z-order', () {
    final data = ByteData(40)
      ..setUint32(0, 0x4d434345)
      ..setUint32(4, 2, Endian.little)
      ..setInt32(36, 1000, Endian.little);
    final index = AntennaIndex(data);
    expect(index.pick(const GeoPoint.fromLatLong(0, .004), 15), 1);
    expect(index.pick(const GeoPoint.fromLatLong(0, .004), 1), 0);
    expect(index.pick(const GeoPoint.fromLatLong(0, .005), 15), isNull);
  });
}
