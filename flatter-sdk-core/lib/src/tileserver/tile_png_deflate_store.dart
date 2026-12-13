import 'dart:math' as math;
import 'dart:typed_data';

/// A portable zlib stream using uncompressed DEFLATE blocks.
Uint8List compressZlib(Uint8List bytes) {
  final output = BytesBuilder(copy: false)..add(const [0x78, 0x01]);
  var a = 1;
  var b = 0;
  var offset = 0;
  do {
    final size = math.min(65535, bytes.length - offset);
    final end = offset + size;
    final complement = size ^ 0xffff;
    output.add([
      end == bytes.length ? 1 : 0,
      size & 255,
      size >> 8,
      complement & 255,
      complement >> 8
    ]);
    final block = Uint8List.sublistView(bytes, offset, end);
    output.add(block);
    for (final byte in block) {
      a = (a + byte) % 65521;
      b = (b + a) % 65521;
    }
    offset = end;
  } while (offset < bytes.length);
  output.add((ByteData(4)..setUint32(0, b * 65536 + a)).buffer.asUint8List());
  return output.takeBytes();
}

Uint8List compressEmptyRows(int size) =>
    compressZlib(Uint8List((size * 4 + 1) * size));
