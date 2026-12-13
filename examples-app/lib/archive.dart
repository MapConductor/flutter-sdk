import 'dart:io';
import 'dart:typed_data';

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
  int _long(int i) => data.getUint64(i, Endian.little);
  static int tileId(int z, int x, int y) {
    var d = ((1 << (2 * z)) - 1) ~/ 3;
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
      2 => gzip.decode(bytes),
      _ => throw UnsupportedError('PMTiles compression $compression'),
    };
  }

  List<_Entry> _directory(int offset, int length) {
    final bytes = _read(offset, length, data.getUint8(97));
    int pos = 0;
    int read() {
      int n = 0;
      for (int shift = 0; shift < 63; shift += 7) {
        final b = bytes[pos++];
        n |= (b & 127) << shift;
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

  Future<List<int>?> raw(
    int z,
    int x,
    int y,
    HttpClient client,
    Uri? url,
  ) async {
    final entry = lookup(z, x, y);
    if (entry == null) return null;
    final start = _long(56) + entry.offset;
    if (url == null) return _read(start, entry.length, 1);
    final req = await client.getUrl(url);
    req.headers.set('Accept-Encoding', 'identity');
    req.headers.set('Range', 'bytes=$start-${start + entry.length - 1}');
    final res = await req.close().timeout(const Duration(seconds: 20));
    if (res.statusCode != 206 ||
        !(res.headers.value('content-range') ?? '').startsWith(
          'bytes $start-',
        )) {
      await res.drain();
      throw HttpException('Invalid PMTiles range response ${res.statusCode}');
    }
    final bytes = BytesBuilder();
    await res.timeout(const Duration(seconds: 20)).forEach(bytes.add);
    if (bytes.length != entry.length)
      throw FormatException('PMTiles tile length');
    return bytes.takeBytes();
  }

  // Both sample archives have a single root directory and no leaf pages.
  Uint8List subset(Map<int, List<int>> tiles, List<double> bounds) {
    if (tiles.isEmpty) throw StateError('No tiles in selection');
    final ids = tiles.keys.toList()..sort();
    final dir = BytesBuilder(), payload = BytesBuilder();
    void put(int n) {
      while (n >= 128) {
        dir.addByte((n & 127) | 128);
        n >>= 7;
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
    final rootBytes = gzip.encode(dir.takeBytes());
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
      h.setUint64(8 + 8 * i, n, Endian.little);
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
  final HttpServer http;
  final archives = <String, Archive>{};
  final saved = <String, Archive>{};
  final client = HttpClient()
    ..autoUncompress = false
    ..connectionTimeout = const Duration(seconds: 10);
  bool airplane = false, fixture = false;
  int generation = 0;
  int fallbacks = 0;
  final cache = <String, Future<List<int>?>>{};
  File file(String name) =>
      File('${Directory.systemTemp.path}/mc-area-$name.pmtiles');
  Future<void> load(String name) async {
    if (!fixture && await file(name).exists())
      saved[name] = Archive(
        ByteData.sublistView(await file(name).readAsBytes()),
      );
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
      () => archives[name]!
          .raw(z, x, y, client, fixture ? null : url)
          .catchError((Object error) {
            if (fallbacks++ == 0)
              stderr.writeln('PMTiles range failed: $error');
            return archives[name]!.raw(z, x, y, client, null);
          }),
    );
  }

  void dispose() {
    client.close(force: true);
    http.close(force: true);
  }

  final hits = <String, int>{};
  static Future<ArchiveServer> start() async {
    final server = ArchiveServer._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    server.http.listen(server._serve);
    return server;
  }

  String get glyphTemplate =>
      'http://127.0.0.1:${http.port}/fonts/{fontstack}/{range}.pbf';
  final glyphs = <String, Uint8List>{};
  Directory get fonts => Directory('${file('florence').path}.fonts');
  Future<Uint8List?> glyph(String name) async {
    if (!RegExp(r'^\d+-\d+\.pbf$').hasMatch(name)) return null;
    final local = File('${fonts.path}/$name');
    if (!fixture && await local.exists()) return local.readAsBytes();
    if (airplane || fixture) return null;
    if (glyphs.containsKey(name)) return glyphs[name];
    final req = await client.getUrl(
      Uri.parse(
        'https://protomaps.github.io/basemaps-assets/fonts/Noto%20Sans%20Regular/$name',
      ),
    );
    req.headers.set('Accept-Encoding', 'identity');
    final res = await req.close().timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      await res.drain();
      return null;
    }
    final out = BytesBuilder();
    await res.timeout(const Duration(seconds: 20)).forEach(out.add);
    return glyphs[name] = out.takeBytes();
  }

  Future<void> saveFonts() async {
    if (fixture) return;
    await glyph('0-255.pbf');
    await fonts.create(recursive: true);
    for (final e in glyphs.entries.toList()) {
      await File('${fonts.path}/${e.key}').writeAsBytes(e.value, flush: true);
    }
  }

  String template(String name) =>
      'http://127.0.0.1:${http.port}/$name/{z}/{x}/{y}?v=$generation';
  Future<void> _serve(HttpRequest request) async {
    final path = request.uri.pathSegments;
    final response = request.response;
    try {
      if (path.length == 3 &&
          path.first == 'fonts' &&
          path[1] == 'Noto Sans Regular') {
        final data = await glyph(path.last);
        if (data == null) {
          response.statusCode = 204;
        } else {
          response.add(data);
        }
        return;
      }
      if (path.length != 4 || !archives.containsKey(path.first)) {
        response.statusCode = 404;
        return;
      }
      final name = path.first;
      final z = int.parse(path[1]),
          x = int.parse(path[2]),
          y = int.parse(path[3]);
      List<int>? tile = saved[name]?.getTile(z, x, y);
      if (tile == null && !airplane) {
        final bytes = await raw(name, z, x, y);
        if (bytes != null)
          tile = name == 'florence' ? gzip.decode(bytes) : bytes;
      }
      if (tile == null) {
        response.statusCode = 204;
        return;
      }
      response.headers.contentType = ContentType.parse(
        name == 'florence'
            ? 'application/vnd.mapbox-vector-tile'
            : 'image/webp',
      );
      response.add(tile);
      hits[name] = (hits[name] ?? 0) + 1;
    } on FormatException {
      response.statusCode = 400;
    } on Exception {
      response.statusCode = 502;
    } finally {
      await response.close();
    }
  }
}
