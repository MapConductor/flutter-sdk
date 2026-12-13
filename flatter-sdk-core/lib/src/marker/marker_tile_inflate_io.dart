import 'dart:io';
import 'dart:typed_data';

Uint8List? inflateMarkerPng(Uint8List compressed, int size) {
  final sink = _LimitedSink(size);
  try {
    final stream = zlib.decoder.startChunkedConversion(sink);
    stream.add(compressed);
    stream.close();
    return sink.length == size ? sink.bytes : null;
  } on FormatException {
    return null;
  }
}

class _LimitedSink implements Sink<List<int>> {
  _LimitedSink(int size) : bytes = Uint8List(size);
  final Uint8List bytes;
  int length = 0;

  @override
  void add(List<int> data) {
    if (data.length > bytes.length - length)
      throw const FormatException('PNG data exceeds dimensions');
    bytes.setRange(length, length + data.length, data);
    length += data.length;
  }

  @override
  void close() {}
}
