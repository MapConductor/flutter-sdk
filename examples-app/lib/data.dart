import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

typedef Json = Map<String, dynamic>;
Json feature(String type, Object coords, String name, [num size = 1]) => {
  'type': 'Feature',
  'properties': {'name': name, 'size': size},
  'geometry': {'type': type, 'coordinates': coords},
};
Json collection(Iterable<dynamic> items) => {
  'type': 'FeatureCollection',
  'features': items.toList(),
};

List<Json> parseKml(String input) {
  final xml = XmlDocument.parse(input);
  return [
    for (final p in xml.findAllElements('Placemark'))
      ...() {
        final name = p.getElement('name')!.innerText;
        final rings = p
            .findAllElements('coordinates')
            .map(
              (n) => n.innerText
                  .trim()
                  .split(RegExp(r'\s+'))
                  .map((s) => s.split(',').take(2).map(double.parse).toList())
                  .toList(),
            )
            .toList();
        Json placemark(String type, Object coords) {
          final item = feature(type, coords, name);
          item['properties'] = {
            'name': name,
            if (p.getElement('description') != null)
              'description': p.getElement('description')!.innerText,
            for (final field in p.findAllElements('Data'))
              field.getAttribute('name')!: field.getElement('value')?.innerText,
          };
          return item;
        }

        if (p.getElement('Polygon') != null)
          return [placemark('Polygon', rings)];
        if (p.getElement('Point') != null)
          return [placemark('Point', rings.first.first)];
        return [placemark('LineString', rings.first)];
      }(),
  ];
}

// Read the original little-endian MCPG v2 streams, including inter-record deltas.
List<Json> boston(ByteData data, GeoRectBounds bounds, {int? area}) {
  int i = 14, lat = 0, lon = 0;
  int u8() => data.getUint8(i++);
  // Arithmetic rather than bit operators: on the web those are unsigned
  // 32-bit, which turns a negative zigzag delta into a huge positive one.
  int number() {
    int v = 0, scale = 1;
    for (int shift = 0; shift <= 35; shift += 7, scale *= 128) {
      final b = u8();
      v += (b & 127) * scale;
      if (b < 128) return v;
    }
    throw const FormatException('MCPG varint');
  }

  int delta() {
    final n = number();
    return n.isOdd ? -((n + 1) ~/ 2) : n ~/ 2;
  }

  if (data.getUint32(0) != 0x4d435047 || data.getUint32(4, Endian.little) != 2)
    throw const FormatException('MCPG v2');
  final f = data.getUint8(12), scale = math.pow(10, data.getUint8(13));
  bool has(int mask) => f & mask != 0;
  final out = <Json>[];
  for (int j = 0; j < data.getUint32(8, Endian.little); j++) {
    var label = '#$j';
    num value = 1;
    if (has(1)) value = (number() - 1) / 10;
    final use = has(2) ? u8() : 8;
    final level = has(4) ? u8() : 0;
    if (has(8)) {
      final len = number();
      if (len > 0)
        label = utf8.decode(
          data.buffer.asUint8List(data.offsetInBytes + i, len),
        );
      i += len;
    }
    if (has(16)) value = u8();
    final rings = <List<List<double>>>[];
    bool visible = false;
    for (int r = number(); r > 0; r--) {
      final ring = <List<double>>[];
      for (int v = number(); v > 0; v--) {
        lat += delta();
        lon += delta();
        final x = lon / scale, y = lat / scale;
        ring.add([x, y]);
        visible = visible || bounds.contains(GeoPoint.fromLatLong(y, x));
      }
      if (!has(32)) ring.add(ring.first);
      rings.add(ring);
    }
    if (area == null ? visible : level <= area) {
      out.add(
        feature(
          has(32) ? 'LineString' : 'Polygon',
          has(32) ? rings.first : rings,
          label,
          value,
        ),
      );
      out.last['properties']['use'] = use;
    }
  }
  return out;
}

List<Json> treesInBounds(ByteData data, GeoRectBounds bounds) {
  var offset = 5;
  int integer() {
    offset += 4;
    return data.getUint32(offset - 4, Endian.little);
  }

  List<String> table() {
    final n = integer();
    return List.generate(n, (_) {
      final length = data.getUint16(offset, Endian.little);
      offset += 2 + length;
      return utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes + offset - length, length),
      );
    });
  }

  final species = table();
  table();
  table();
  final n = integer();
  final output = <Json>[];
  for (int j = 0; j < n; j++, offset += 20) {
    double coord(int k) => data.getFloat32(k, Endian.little);
    final y = coord(offset), x = coord(offset + 4);
    if (!bounds.contains(GeoPoint.fromLatLong(y, x))) continue;
    final label = species[data.getUint16(offset + 8, Endian.little)];
    final val = data.getFloat32(offset + 10, Endian.little);
    final row = feature('Point', [x, y], label, val.isFinite ? val : 0);
    output.add(row);
  }
  return output;
}

Future<Json> dataset(
  String id,
  GeoRectBounds bounds, {
  int variant = 0,
  int? area,
}) async {
  if (id == 'kml-layer')
    return collection(
      parseKml(await rootBundle.loadString('assets/sample.kml')),
    );
  if (id.startsWith('boston-')) {
    final file = id == 'boston-roads'
        ? 'city-roads'
        : ['downtown', 'city-buildings', 'city-parcels'][variant % 3];
    return collection(
      boston(
        await rootBundle.load('assets/boston/boston-$file.bin'),
        bounds,
        area: area,
      ),
    );
  }
  if (id == 'marker-streettree')
    return collection(
      treesInBounds(await rootBundle.load('assets/tokyo-trees.bin'), bounds),
    );
  if (id == 'geojson-layer') {
    final data = await railroads();
    return collection(
      (data['features'] as List).where(
        (r) => (r['geometry']['coordinates'] as List).any(
          (p) => bounds.contains(
            GeoPoint.fromLatLong(
              (p[1] as num).toDouble(),
              (p[0] as num).toDouble(),
            ),
          ),
        ),
      ),
    );
  }
  final file = id == 'geojson-basic' ? 'dubai' : 'post';
  return jsonDecode(await rootBundle.loadString('assets/$file.geojson'))
      as Json;
}

/// 国土数値情報 鉄道データ, kept zipped as android-sdk's example-app keeps it
/// (`N02-22_GML.zip`, read in `ExampleGeoJSONLayerLoader`). Unzipped once;
/// the page filters it again on every camera change.
Future<Json> railroads() => _railroads ??= _loadRailroads();
Future<Json>? _railroads;

Future<Json> _loadRailroads() async {
  const entry = 'N02-22_GML/N02-22_RailroadSection.geojson';
  final zip = await rootBundle.load('assets/N02-22_GML.zip');
  final file = ZipDecoder()
      .decodeBytes(zip.buffer.asUint8List(zip.offsetInBytes, zip.lengthInBytes))
      .findFile(entry);
  if (file == null) throw FormatException('$entry was not found');
  return jsonDecode(utf8.decode(file.content)) as Json;
}
