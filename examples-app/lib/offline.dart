import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

import 'platform/platform.dart';

/// Shortbread resources served from a local endpoint (loopback HTTP on
/// Android/iOS, an in-process `LocalTileServer` route on the web).
class AreaPackage {
  static const template =
      'https://vector.openstreetmap.org/shortbread_v1/{z}/{x}/{y}.mvt';
  static const minZoom = 0, maxZoom = 14;
  final _tiles = <String, Uint8List>{};
  final bool fixture;
  AreaPackage({this.fixture = false});
  static const file = 'mapconductor-shortbread-v1.json';
  int hits = 0;
  int get length => _tiles.keys.where((k) => k.startsWith('tiles/')).length;
  int get glyphs => _tiles.keys.where((k) => k.startsWith('glyphs/')).length;
  int get sprites => _tiles.keys.where((k) => k.startsWith('sprite')).length;
  int get kb => _tiles.values.fold<int>(0, (sum, v) => sum + v.length) ~/ 1024;
  final _observed = <String, Uint8List>{};
  LocalEndpoint? server;
  bool airplane = false;
  int fetched = 0, misses = 0;
  Future<Uint8List> fetch(String path) async {
    if (fixture) return Uint8List(0);
    final url = path.startsWith('tiles/')
        ? 'https://vector.openstreetmap.org/shortbread_v1/${path.substring(6)}'
        : path.startsWith('sprite')
        ? 'https://tiles.versatiles.org/assets/sprites/base${path.substring(6)}'
        : 'https://tiles.versatiles.org/assets/$path';
    final response = await fetchBytes(url);
    if (response.status != 200 && response.status != 204) {
      throw FetchException('$path: HTTP ${response.status}');
    }
    fetched++;
    return response.body;
  }

  Future<String> serve() async {
    final current = server = await LocalEndpoint.start((segments) async {
      try {
        final path = segments.skip(1).join('/');
        if (!RegExp(
          r'^(tiles/\d+/\d+/\d+\.mvt|glyphs/[a-zA-Z0-9_, -]+/\d+-\d+\.pbf|sprite(@2x)?\.(json|png))$',
        ).hasMatch(path)) {
          return const EndpointReply(404);
        }
        final bytes = _tiles[path];
        if (bytes != null) {
          if (path.startsWith('tiles/')) hits++;
          return EndpointReply(200, bytes);
        } else if (airplane) {
          misses++;
          return const EndpointReply(204);
        } else {
          final data = await fetch(path);
          if (!path.startsWith('tiles/')) _observed[path] = data;
          return EndpointReply(200, data);
        }
      } catch (_) {
        return const EndpointReply(502);
      }
    });
    return current.baseUrl;
  }

  void dispose() {
    server?.close();
  }

  Future<void> clear() async {
    _tiles.clear();
    hits = 0;
    if (!fixture) await deleteFile(file);
  }

  Uint8List? tile(String xyz) => _tiles['tiles/$xyz.mvt'];

  static Iterable<String> keys(
    GeoPointInterface a,
    GeoPointInterface b, {
    int first = minZoom,
    int last = maxZoom,
  }) sync* {
    for (int z = first; z <= last; z++) {
      final n = 1 << z;
      (int, int) tile(GeoPointInterface p) {
        final v = WebMercator.project(p);
        return (
          ((1 + v.x / WEB_MERCATOR_MAX_EXTENT_METERS) * n / 2).floor().clamp(
            0,
            n - 1,
          ),
          ((1 - v.y / WEB_MERCATOR_MAX_EXTENT_METERS) * n / 2).floor().clamp(
            0,
            n - 1,
          ),
        );
      }

      final (x1, y1) = tile(a);
      final (x2, y2) = tile(b);
      for (int x = math.min(x1, x2); x <= math.max(x1, x2); x++) {
        for (int y = math.min(y1, y2); y <= math.max(y1, y2); y++) {
          yield '$z/$x/$y';
        }
      }
    }
  }

  Future<void> load() async {
    final saved = fixture ? null : await readFile(file);
    if (saved == null) return;
    final data = jsonDecode(utf8.decode(saved)) as Map;
    for (final e in data.entries) {
      _tiles[e.key] = base64Decode(e.value);
    }
  }

  Future<void> save(
    GeoPointInterface a,
    GeoPointInterface b,
    void Function(String) progress,
  ) async {
    final ids = keys(a, b).take(20001).toList();
    if (ids.length > 20000)
      throw StateError(
        'more than 20000 tiles; shrink the area or the zoom range',
      );
    final next = <String, Uint8List>{..._observed};
    int completed = 0;
    final queue = ids.iterator;
    Future<void> worker() async {
      while (queue.moveNext()) {
        final key = 'tiles/${queue.current}.mvt';
        next[key] = _tiles[key] ?? await fetch(key);
        progress('downloading: ${++completed} / ${ids.length}');
      }
    }

    await Future.wait(List.generate(3, (_) => worker()));
    if (!fixture) {
      for (final ratio in ['', '@2x']) {
        for (final ext in ['png', 'json']) {
          final key = 'sprite$ratio.$ext';
          next[key] ??= await fetch(key);
        }
      }
      next.addAll(_observed);
      await writeFile(
        file,
        utf8.encode(
          jsonEncode(next.map((k, v) => MapEntry(k, base64Encode(v)))),
        ),
      );
    }
    _tiles
      ..clear()
      ..addAll(next);
    hits = 0;
  }
}
