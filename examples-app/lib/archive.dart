import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'platform/platform.dart';

typedef _Entry = ({int id, int run, int offset, int length});

/// PMTiles v3, following android-pmtiles/PMTilesArchive.kt. The two bundled
/// archives use gzip directories and either MVT (gzip) or WebP (identity).
class Archive {
  Archive(this.data) {
    if (data.lengthInBytes < 127 ||
        data.getUint32(0) != 0x504d5469 ||
        data.getUint8(7) != 3)
      throw const FormatException('PMTiles v3');
    root = _directory(_long(8), _long(16));
  }
  final ByteData data;
  late final List<_Entry> root;
  final _leaves = <int, List<_Entry>>{};
  int get minZoom => data.getUint8(100);
  int get maxZoom => data.getUint8(101);
  // Two 32-bit halves: dart2js has no 64-bit ByteData accessors, and every
  // offset in these archives is far below 2^53.
  int _long(int i) =>
      data.getUint32(i, Endian.little) +
      data.getUint32(i + 4, Endian.little) * 0x100000000;
  static int tileId(int z, int x, int y) {
    // (4^z - 1) / 3 tiles above zoom z, summed without a 2z-bit shift.
    var d = 0;
    for (int i = 0; i < z; i++) {
      d = d * 4 + 1;
    }
    for (int s = (1 << z) >> 1; s > 0; s >>= 1) {
      final rx = x & s == 0 ? 0 : 1, ry = y & s == 0 ? 0 : 1;
      d += s * s * ((3 * rx) ^ ry);
      if (ry == 0) {
        if (rx == 1) {
          x = s - 1 - x;
          y = s - 1 - y;
        }
        (x, y) = (y, x);
      }
    }
    return d;
  }

  List<int> _read(int offset, int size, int compression) {
    final bytes = Uint8List.sublistView(data, offset, offset + size);
    return switch (compression) {
      1 => bytes,
      2 => gunzip(bytes),
      _ => throw UnsupportedError('PMTiles compression $compression'),
    };
  }

  List<_Entry> _directory(int offset, int length) {
    final bytes = _read(offset, length, data.getUint8(97));
    int pos = 0;
    int read() {
      // Multiplication, not `<<`: on the web shifts are 32-bit.
      int n = 0, scale = 1;
      for (int shift = 0; shift < 63; shift += 7, scale *= 128) {
        final b = bytes[pos++];
        n += (b & 127) * scale;
        if (b < 128) return n;
      }
      throw const FormatException('Invalid PMTiles varint');
    }

    final n = read();
    if (n > bytes.length) throw const FormatException('Directory count');
    int id = 0;
    final ids = List.generate(n, (_) => id += read());
    final runs = List.generate(n, (_) => read()),
        sizes = List.generate(n, (_) => read());
    int end = 0;
    return List.generate(n, (i) {
      final v = read();
      final start = v == 0 ? end : v - 1;
      end = start + sizes[i];
      return (id: ids[i], run: runs[i], offset: start, length: sizes[i]);
    });
  }

  List<int>? getTile(int z, int x, int y) {
    final entry = lookup(z, x, y);
    return entry == null
        ? null
        : _read(_long(56) + entry.offset, entry.length, data.getUint8(98));
  }

  _Entry? lookup(int z, int x, int y) {
    if (z < minZoom ||
        z > maxZoom ||
        x < 0 ||
        y < 0 ||
        x >= 1 << z ||
        y >= 1 << z)
      return null;
    final id = tileId(z, x, y);
    var entries = root;
    for (int depth = 0; depth < 4; depth++) {
      var lo = 0, hi = entries.length;
      while (lo < hi) {
        final mid = (lo + hi) ~/ 2;
        if (entries[mid].id <= id) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
      if (lo == 0) return null;
      final e = entries[lo - 1];
      if (e.run > 0) return id < e.id + e.run ? e : null;
      entries = _leaves.putIfAbsent(
        e.offset,
        () => _directory(_long(40) + e.offset, e.length),
      );
    }
    throw const FormatException('PMTiles directory depth');
  }

  Future<List<int>?> raw(int z, int x, int y, Uri? url) async {
    final entry = lookup(z, x, y);
    if (entry == null) return null;
    final start = _long(56) + entry.offset;
    if (url == null) return _read(start, entry.length, 1);
    final res = await fetchBytes(
      url.toString(),
      raw: true,
      headers: {
        'Accept-Encoding': 'identity',
        'Range': 'bytes=$start-${start + entry.length - 1}',
      },
      timeout: const Duration(seconds: 20),
    );
    // A browser shows Content-Range only when the server exposes it to CORS;
    // there the length check below is what rules out a whole-file answer.
    final range = res.header('content-range');
    if (res.status != 206 ||
        (range == null ? !kIsWeb : !range.startsWith('bytes $start-'))) {
      throw FetchException('Invalid PMTiles range response ${res.status}');
    }
    if (res.body.length != entry.length)
      throw FormatException('PMTiles tile length');
    return res.body;
  }

  // Both sample archives have a single root directory and no leaf pages.
  Uint8List subset(Map<int, List<int>> tiles, List<double> bounds) {
    if (tiles.isEmpty) throw StateError('No tiles in selection');
    final ids = tiles.keys.toList()..sort();
    final dir = BytesBuilder(), payload = BytesBuilder();
    void put(int n) {
      while (n >= 128) {
        dir.addByte((n % 128) | 128);
        n ~/= 128;
      }
      dir.addByte(n);
    }

    put(ids.length);
    int previous = 0;
    for (final id in ids) {
      put(id - previous);
      previous = id;
    }
    for (final _ in ids) {
      put(1);
    }
    for (final id in ids) {
      put(tiles[id]!.length);
      payload.add(tiles[id]!);
    }
    for (int i = 0; i < ids.length; i++) {
      put(i == 0 ? 1 : 0);
    }
    final rootBytes = gzipBytes(dir.takeBytes());
    final metadata = _read(_long(24), _long(32), 1);
    final offset = 127 + rootBytes.length + metadata.length;
    final header = Uint8List.fromList(_read(0, 127, 1));
    final h = ByteData.sublistView(header);
    final fields = [
      127,
      rootBytes.length,
      127 + rootBytes.length,
      metadata.length,
      offset,
      0,
      offset,
      payload.length,
      ids.length,
      ids.length,
      ids.length,
    ];
    for (final (i, n) in fields.indexed) {
      h
        ..setUint32(8 + 8 * i, n % 0x100000000, Endian.little)
        ..setUint32(12 + 8 * i, n ~/ 0x100000000, Endian.little);
    }
    for (final (i, v) in bounds.indexed) {
      h.setInt32(102 + 4 * i, (v * 1e7).round(), Endian.little);
    }
    for (int i = 0; i < 2; i++) {
      h.setInt32(
        119 + 4 * i,
        ((bounds[i] + bounds[i + 2]) * 5e6).round(),
        Endian.little,
      );
    }
    return (BytesBuilder()
          ..add(header)
          ..add(rootBytes)
          ..add(metadata)
          ..add(payload.takeBytes()))
        .takeBytes();
  }
}

class ArchiveServer {
  ArchiveServer._(this.http);
  final LocalEndpoint http;
  final archives = <String, Archive>{};
  final saved = <String, Archive>{};
  bool airplane = false, fixture = false;
  int generation = 0;
  int fallbacks = 0;
  final cache = <String, Future<List<int>?>>{};

  /// Where an extracted archive is kept (see [writeFile]).
  String file(String name) => 'mc-area-$name.pmtiles';
  Future<void> load(String name) async {
    final bytes = fixture ? null : await readFile(file(name));
    if (bytes != null) saved[name] = Archive(ByteData.sublistView(bytes));
  }

  Future<List<int>?> raw(String name, int z, int x, int y) {
    final url = Uri.parse(
      name == 'florence'
          ? 'https://pmtiles.io/protomaps(vector)ODbL_firenze.pmtiles'
          : 'https://pmtiles.io/usgs-mt-whitney-8-15-webp-512.pmtiles',
    );
    final key = '$name/$z/$x/$y';
    return cache.putIfAbsent(
      key,
      () => archives[name]!.raw(z, x, y, fixture ? null : url).catchError((
        Object error,
      ) {
        if (fallbacks++ == 0) logError('PMTiles range failed: $error');
        return archives[name]!.raw(z, x, y, null);
      }),
    );
  }

  void dispose() {
    http.close();
  }

  final hits = <String, int>{};
  static Future<ArchiveServer> start() async {
    late final ArchiveServer server;
    server = ArchiveServer._(
      await LocalEndpoint.start((path) => server._serve(path)),
    );
    return server;
  }

  String get glyphTemplate => '${http.baseUrl}/fonts/{fontstack}/{range}.pbf';
  final glyphs = <String, Uint8List>{};
  String get fonts => '${file('florence')}.fonts';
  Future<Uint8List?> glyph(String name) async {
    if (!RegExp(r'^\d+-\d+\.pbf$').hasMatch(name)) return null;
    final local = fixture ? null : await readFile('$fonts/$name');
    if (local != null) return local;
    if (airplane || fixture) return null;
    if (glyphs.containsKey(name)) return glyphs[name];
    final res = await fetchBytes(
      'https://protomaps.github.io/basemaps-assets/fonts/Noto%20Sans%20Regular/$name',
      raw: true,
      headers: const {'Accept-Encoding': 'identity'},
      timeout: const Duration(seconds: 20),
    );
    if (res.status != 200) return null;
    return glyphs[name] = res.body;
  }

  Future<void> saveFonts() async {
    if (fixture) return;
    await glyph('0-255.pbf');
    for (final e in glyphs.entries.toList()) {
      await writeFile('$fonts/${e.key}', e.value);
    }
  }

  String template(String name) =>
      '${http.baseUrl}/$name/{z}/{x}/{y}?v=$generation';
  Future<EndpointReply> _serve(List<String> path) async {
    try {
      if (path.length == 3 &&
          path.first == 'fonts' &&
          path[1] == 'Noto Sans Regular') {
        final data = await glyph(path.last);
        return data == null
            ? const EndpointReply(204)
            : EndpointReply(200, data);
      }
      if (path.length != 4 || !archives.containsKey(path.first)) {
        return const EndpointReply(404);
      }
      final name = path.first;
      final z = int.parse(path[1]),
          x = int.parse(path[2]),
          y = int.parse(path[3]);
      List<int>? tile = saved[name]?.getTile(z, x, y);
      if (tile == null && !airplane) {
        final bytes = await raw(name, z, x, y);
        if (bytes != null) tile = name == 'florence' ? gunzip(bytes) : bytes;
      }
      if (tile == null) return const EndpointReply(204);
      hits[name] = (hits[name] ?? 0) + 1;
      return EndpointReply(
        200,
        Uint8List.fromList(tile),
        name == 'florence'
            ? 'application/vnd.mapbox-vector-tile'
            : 'image/webp',
      );
    } on FormatException {
      return const EndpointReply(400);
    } on Exception {
      return const EndpointReply(502);
    }
  }
}
