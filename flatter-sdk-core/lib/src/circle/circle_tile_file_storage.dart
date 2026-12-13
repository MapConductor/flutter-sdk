import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../internal_map_conductor_api.dart';
import '../shapetile/shape_tile_storage.dart';
import 'circle_tile_geometry.dart';

const supportsCircleFiles = true;
const _header = 16, _record = 80, _perBlock = 512, _block = _record * _perBlock;
const _le = Endian.little;
double _stroke(TileCircle? item) =>
    item != null && item.strokeVisible ? item.strokeWidth : 0;

ShapeTileStorage<TileCircle> createCircleStorage(
        int size, TileCircle? Function(int) itemAt, StorageOrder order) =>
    CircleTileFileStorage.create(
        Directory('${Directory.systemTemp.path}/mapconductor-circle-geometry'),
        size,
        itemAt,
        order: order);

/// Android MCCR v1. Slots remain in draw order even when records are
/// physically clustered by Morton cell. Updates share an immutable file.
@InternalMapConductorApi()
class CircleTileFileStorage extends ShapeTileStorage<TileCircle> {
  static const MAX_BLOCKS = 48;
  static const _maxOverrides = 2048;
  CircleTileFileStorage._(
      this._file, this.size, this.maxStroke, this.storageOrder,
      [this._overrides = const {}]) {
    _file.references++;
  }
  final _SharedFile _file;
  @override
  final int size;
  @override
  final double maxStroke;
  @override
  final StorageOrder? storageOrder;
  final Map<int, TileCircle?> _overrides;
  File get cacheFile => _file.path;
  int get cachedBytes => _file.blocks.length * _block;
  int get allocatedReadBuffers => _file.allocated;
  int _position(int i) => storageOrder?.positionOf[i] ?? i;

  static CircleTileFileStorage create(
      Directory directory, int size, TileCircle? Function(int) itemAt,
      {void Function() checkCancelled = _neverCancelled, StorageOrder? order}) {
    if (size < 0 ||
        size > 0x7fffffff ||
        order != null && order.indexAt.length != size)
      throw ArgumentError('Invalid circle storage size or order');
    directory.createSync(recursive: true);
    final suffix = Random.secure().nextInt(1 << 32);
    final path = File(
        '${directory.path}/circle-geometry-$pid-${DateTime.now().microsecondsSinceEpoch}-$suffix.bin');
    path.createSync(exclusive: true);
    RandomAccessFile? handle;
    try {
      handle = path.openSync(mode: FileMode.write);
      final header = ByteData(_header)
        ..setUint32(0, 0x5243434d, _le)
        ..setUint32(4, 1, _le)
        ..setUint32(8, size, _le)
        ..setUint32(12, _record, _le);
      handle.writeFromSync(header.buffer.asUint8List());
      final bytes = ByteData(_block);
      double widest = 0;
      for (int pos = 0; pos < size; pos++) {
        if (pos % 4096 == 0) checkCancelled();
        final item = itemAt(order?.indexAt[pos] ?? pos);
        widest = max(widest, _stroke(item));
        _encode(bytes, (pos % _perBlock) * _record, item);
        final length = (pos % _perBlock + 1) * _record;
        if (length == _block || pos + 1 == size)
          handle.writeFromSync(bytes.buffer.asUint8List(), 0, length);
      }
      return CircleTileFileStorage._(
          _SharedFile(path, handle, size), size, widest, order);
    } catch (_) {
      try {
        handle?.closeSync();
      } finally {
        if (path.existsSync()) path.deleteSync();
      }
      rethrow;
    }
  }

  @override
  TileCircle? operator [](int index) {
    if (index < 0 || index >= size) return null;
    if (_overrides.containsKey(index)) return _overrides[index];
    final pos = _position(index);
    return _decode(_file.read(pos ~/ _perBlock), pos % _perBlock * _record);
  }

  @override
  List<double>? bbox(int index) {
    if (index < 0 || index >= size) return null;
    if (_overrides.containsKey(index)) return _overrides[index]?.bbox;
    final pos = _position(index), offset = pos % _perBlock * _record;
    final b = _file.read(pos ~/ _perBlock);
    return b.getUint32(offset + 76, _le) & 1 == 0 ? null : _bounds(b, offset);
  }

  /// The byte view is valid only during the callback. k refers to indices[k].
  void forEachRecord(List<int> indices, void Function() checkCancelled,
      void Function(int, ByteData?, int, TileCircle?) action) {
    final sorted = Int64List(indices.length);
    var count = 0;
    for (final (k, i) in indices.indexed) {
      if (i < 0 || i >= size) continue;
      if (_overrides.containsKey(i)) {
        action(k, null, 0, _overrides[i]);
        continue;
      }
      sorted[count++] = (_position(i) << 32) | k;
    }
    if (storageOrder != null) Int64List.sublistView(sorted, 0, count).sort();
    final scratch = ByteData(_block);
    var last = -1;
    for (var i = 0; i < count; i++) {
      final pos = sorted[i] >> 32, block = pos ~/ _perBlock;
      if (block != last) {
        checkCancelled();
        scratch.buffer
            .asUint8List()
            .setAll(0, _file.read(block).buffer.asUint8List());
        last = block;
      }
      action(sorted[i] & 0xffffffff, scratch, pos % _perBlock * _record, null);
    }
  }

  @override
  void forEachItem(List<int> indices, void Function() checkCancelled,
      void Function(int, TileCircle?) action) {
    forEachRecord(indices, checkCancelled,
        (k, b, p, v) => action(k, b == null ? v : _decode(b, p)));
    for (final (k, i) in indices.indexed) {
      if (i < 0 || i >= size) action(k, null);
    }
  }

  @override
  ShapeTileStorage<TileCircle> updated(List<(int, TileCircle?)> updates) {
    final changed = Map<int, TileCircle?>.of(_overrides);
    var widest = maxStroke;
    bool compact = false;
    for (final (i, v) in updates) {
      if (i < 0 || i >= size) continue;
      widest = max(widest, _stroke(v));
      if (changed.length == _maxOverrides && !changed.containsKey(i))
        compact = true;
      if (!compact) changed[i] = v;
    }
    if (!compact)
      return CircleTileFileStorage._(
          _file, size, widest, storageOrder, changed);
    final next =
        create(cacheFile.parent, size, (i) => this[i], order: storageOrder);
    try {
      final record = ByteData(_record);
      for (final (i, v) in updates) {
        if (i < 0 || i >= size) continue;
        _encode(record, 0, v);
        next._file.handle
          ..setPositionSync(_header + _position(i) * _record)
          ..writeFromSync(record.buffer.asUint8List());
      }
      return CircleTileFileStorage._(next._file, size, widest, storageOrder);
    } finally {
      next.release();
    }
  }

  @override
  void close() => _file.release();
}

class _SharedFile {
  _SharedFile(this.path, this.handle, this.size);
  final File path;
  final RandomAccessFile handle;
  final int size;
  final blocks = <int, ByteData>{};
  int references = 0, allocated = 0;
  ByteData read(int block) {
    var b = blocks.remove(block);
    if (b == null) {
      if (blocks.length == CircleTileFileStorage.MAX_BLOCKS) {
        b = blocks.remove(blocks.keys.first)!;
      } else {
        b = ByteData(_block);
        allocated++;
      }
      final start = block * _block,
          length = min(_block, size * _record - start);
      handle.setPositionSync(_header + start);
      final bytes = b.buffer.asUint8List();
      for (int at = 0; at < length;) {
        final n = handle.readIntoSync(bytes, at, length);
        if (n == 0)
          throw FileSystemException('Truncated circle cache', path.path);
        at += n;
      }
    }
    blocks[block] = b;
    return b;
  }

  void release() {
    if (--references != 0) return;
    blocks.clear();
    try {
      handle.closeSync();
    } finally {
      if (path.existsSync()) path.deleteSync();
    }
  }
}

void _encode(ByteData b, int p, TileCircle? v) {
  if (v == null) {
    b.setUint32(p + 76, 0, _le);
    return;
  }
  b
    ..setFloat64(p, v.latitude, _le)
    ..setFloat64(p + 8, v.longitude, _le)
    ..setFloat64(p + 16, v.radiusMeters, _le)
    ..setFloat64(p + 24, v.x, _le)
    ..setFloat64(p + 32, v.y, _le)
    ..setFloat64(p + 40, v.halfWidth, _le)
    ..setFloat64(p + 48, v.northY, _le)
    ..setFloat64(p + 56, v.southY, _le)
    ..setUint32(p + 64, v.fill, _le)
    ..setUint32(p + 68, v.stroke, _le)
    ..setFloat32(p + 72, v.strokeWidth, _le)
    ..setUint32(p + 76, v.geodesic ? 3 : 1, _le);
}

Float64List _bounds(ByteData b, int p) {
  final x = b.getFloat64(p + 24, _le), half = b.getFloat64(p + 40, _le);
  return Float64List.fromList([
    x - half,
    b.getFloat64(p + 48, _le),
    x + half,
    b.getFloat64(p + 56, _le)
  ]);
}

TileCircle? _decode(ByteData b, int p) {
  final flags = b.getUint32(p + 76, _le);
  if (flags & 1 == 0) return null;
  double at(int i) => b.getFloat64(p + i, _le);
  return TileCircle(
      latitude: at(0),
      longitude: at(8),
      radiusMeters: at(16),
      geodesic: flags & 2 != 0,
      x: at(24),
      y: at(32),
      halfWidth: at(40),
      northY: at(48),
      southY: at(56),
      bbox: _bounds(b, p),
      fill: b.getUint32(p + 64, _le),
      stroke: b.getUint32(p + 68, _le),
      strokeWidth: b.getFloat32(p + 72, _le));
}

void _neverCancelled() {}
