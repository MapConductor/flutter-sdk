import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

Uint8List compressZlib(Uint8List bytes) =>
    Uint8List.fromList(zlib.encode(bytes));

Uint8List compressEmptyRows(int size) {
  final encoded = BytesBuilder(copy: false);
  final compressor = zlib.encoder.startChunkedConversion(_PngByteSink(encoded));
  final row = Uint8List(size * 4 + 1);
  for (int i = 0; i < size; i++) {
    compressor.add(row);
  }
  compressor.close();
  return encoded.takeBytes();
}

class _PngByteSink extends ByteConversionSinkBase {
  _PngByteSink(this.bytes);

  final BytesBuilder bytes;

  @override
  void add(List<int> chunk) => bytes.add(chunk);

  @override
  void close() {}
}
