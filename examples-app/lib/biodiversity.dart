import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'data.dart';

const taxa = {'Aves': 'Birds', 'Insecta': 'Insects', 'Mammalia': 'Mammals'};

/// The Android proxy groups by geohash. Each character contributes five
/// alternating longitude/latitude bits, starting with longitude.
int precisionFor(double zoom) {
  final target = 360 * 40 / 256 / math.pow(2, zoom);
  var best = 2;
  var error = double.infinity;
  for (int p = 2; p <= 7; p++) {
    final difference = math.log(360 / (1 << ((p * 5 + 1) ~/ 2)) / target).abs();
    if (difference < error) {
      best = p;
      error = difference;
    }
  }
  return best;
}

const cloudEndpoint = String.fromEnvironment('MC_CLOUD_ENDPOINT');
const cloudWarning =
    'This page needs a MapConductor query proxy. Set MC_CLOUD_ENDPOINT in secrets.properties.';

class Biodiversity {
  String taxon = 'Aves';
  int year = 2024, month = 5, precision = 2;
  bool monthly = false, species = false;
  String label = '';
  final cache = <String, Json>{};
  List get where => [
    'all',
    [
      '==',
      ['get', 'class'],
      taxon,
    ],
    if (monthly) ...[
      [
        '>=',
        ['get', 'year'],
        2010,
      ],
      [
        '==',
        ['get', 'month'],
        month,
      ],
    ] else
      [
        '==',
        ['get', 'year'],
        year,
      ],
  ];
  Json request(List<double> bounds) => {
    'source': 'occurrences',
    'bbox': bounds,
    'where': where,
    'aggregate': {
      'groupBy': [
        ['geohash', precision],
      ],
      'metrics': {
        'records': ['count'],
        'species': ['countDistinct', 'species'],
      },
    },
  };
  Future<Json> query(Json body) async {
    final key = jsonEncode(body);
    if (cache.containsKey(key)) return cache[key]!;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(Uri.parse('$cloudEndpoint/v1/query'));
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(key));
      final res = await req.close().timeout(const Duration(seconds: 60));
      final data = jsonDecode(await utf8.decoder.bind(res).join()) as Json;
      if (res.statusCode ~/ 100 != 2)
        throw HttpException(
          data['error']?['message'] ?? 'HTTP ${res.statusCode}',
        );
      return cache[key] = data;
    } finally {
      client.close(force: true);
    }
  }

  Future<Json> load(List<double> bounds, double zoom) async {
    precision = precisionFor(zoom);
    label = '';
    if (cloudEndpoint.isEmpty) return collection([]);
    try {
      final raw = await query(request(bounds));
      final rows = (raw['features'] as List).cast<Json>();
      final key = species ? 'species' : 'records';
      int value(Json row) =>
          math.max(1, (row['properties'][key] as num).toInt());
      final maximum = rows.map(value).fold<int>(1, math.max);
      const ramp = [
        '#ffffcc',
        '#c7e9b4',
        '#7fcdbb',
        '#41b6c4',
        '#1d91c0',
        '#225ea8',
        '#0c2c84',
      ];
      for (final row in rows) {
        row['properties']['colour'] =
            ramp[maximum == 1
                ? 6
                : (6 * math.log(value(row)) / math.log(maximum)).round()];
      }
      final mb = (raw['stats']?['bytesBilled'] ?? 0) / 1000000;
      label =
          '${rows.length} cells · geohash $precision · max $maximum · ${mb.toStringAsFixed(1)} MB';
      return collection(rows);
    } catch (e) {
      label = e.toString();
      return collection([]);
    }
  }

  static List<double> geohashBounds(String cell) {
    final box = <double>[-180, -90, 180, 90];
    int axis = 0;
    for (final char in cell.split('')) {
      final code = '0123456789bcdefghjkmnpqrstuvwxyz'.indexOf(char);
      if (code < 0) throw FormatException('Invalid geohash', cell);
      for (int bit = 16; bit > 0; bit >>= 1) {
        box[axis + (code & bit == 0 ? 2 : 0)] = (box[axis] + box[axis + 2]) / 2;
        axis = 1 - axis;
      }
    }
    return box;
  }

  Future<String> topSpecies(String cell) async {
    final result = await query({
      'source': 'occurrences',
      'bbox': geohashBounds(cell),
      'where': [
        'all',
        where,
        [
          '!=',
          ['get', 'species'],
          null,
        ],
      ],
      'aggregate': {
        'groupBy': [
          ['get', 'species'],
        ],
        'metrics': {
          'n': ['count'],
        },
        'orderBy': [
          ['n', 'desc'],
        ],
        'limit': 5,
      },
    });
    return [
      for (final row in result['features'])
        "${row['properties']['species']} ×${row['properties']['n']}",
    ].join('\n');
  }
}
