import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mapconductor_examples/antenna.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('full OpenCellID dataset and carriers', () async {
    final bytes = await rootBundle.load('assets/antennas/us-antennas.bin');
    final table = AntennaTable(bytes);
    expect(table.length, 723800);
    final counts = List.filled(4, 0);
    for (int i = 0; i < table.length; i++) {
      counts[table.carrierAt(i)]++;
    }
    expect(counts, [199569, 372599, 147164, 4468]);
    expect(table[0].lat, bytes.getInt32(8, Endian.little) / 1e5);
    expect(table[0].registration, 0);
  });
  test('a record out of range is refused', () {
    ByteData record(double radius) => ByteData(24)
      ..setUint32(0, 0x4d434345)
      ..setUint32(4, 1, Endian.little)
      ..setFloat32(16, radius, Endian.little)
      ..setInt32(20, 2000, Endian.little);
    expect(AntennaTable(record(500)).carrierAt(0), 2);
    expect(() => AntennaTable(record(0)), throwsFormatException);
  });
}
