import 'dart:typed_data';

const carrierNames = ['AT&T', 'T-Mobile / Sprint', 'Verizon', 'Others'];
const carrierColors = [0xff2563eb, 0xffdb2777, 0xffd97706, 0xff64748b];

/// One OpenCellID record of `us-antennas.bin`.
class Antenna {
  const Antenna(this.lat, this.lon, this.registration, this.carrier);
  final double lat, lon;
  final int registration, carrier;
}

/// The records of `us-antennas.bin` (MCCE), kept packed: android's
/// `AntennaTable`. A record is read when it is needed.
class AntennaTable {
  AntennaTable(this.data) : length = _length(data) {
    for (int i = 0; i < length; i++) {
      final a = this[i];
      final radius = data.getFloat32(8 + 16 * i + 8, Endian.little);
      if (!(a.lat.abs() <= 90) ||
          !(a.lon.abs() <= 180) ||
          !(radius > 0 && radius <= 100000) ||
          a.carrier < 0 ||
          a.carrier > 3) {
        throw FormatException('Invalid antenna $i');
      }
    }
  }

  final ByteData data;
  final int length;

  static int _length(ByteData bytes) {
    if (bytes.lengthInBytes < 8 || bytes.getUint32(0) != 0x4d434345) {
      throw const FormatException('MCCE');
    }
    final n = bytes.getUint32(4, Endian.little);
    if (bytes.lengthInBytes != 8 + 16 * n) {
      throw const FormatException('MCCE length');
    }
    return n;
  }

  Antenna operator [](int index) {
    final p = 8 + 16 * index;
    return Antenna(
      data.getInt32(p, Endian.little) / 1e5,
      data.getInt32(p + 4, Endian.little) / 1e5,
      index,
      carrierAt(index),
    );
  }

  int carrierAt(int index) =>
      data.getInt32(8 + 16 * index + 12, Endian.little) ~/ 1000;
}
