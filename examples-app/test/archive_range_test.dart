import 'dart:io';

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mapconductor_examples/archive.dart';
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

void main() {
  test('PMTiles HTTP reader requests exactly one compressed tile', () async {
    final data = ByteData.sublistView(
      await File('assets/florence.pmtiles').readAsBytes(),
    );
    final a = Archive(data);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await server.close(force: true);
    });
    int length = 0;
    server.listen((req) async {
      final match = RegExp(r'^bytes=(\d+)-(\d+)$')
          .firstMatch(req.headers.value('range')!)!;
      final start = int.parse(match.group(1)!),
          end = int.parse(match.group(2)!);
      length = end - start + 1;
      req.response.statusCode = 206;
      req.response.headers.set(
        'Content-Range',
        'bytes $start-$end/${data.lengthInBytes}',
      );
      req.response.add(Uint8List.sublistView(data, start, end + 1));
      await req.response.close();
    });
    final p = WebMercator.project(const GeoPoint.fromLatLong(43.7696, 11.2558));
    final x = ((1 + p.x / WEB_MERCATOR_MAX_EXTENT_METERS) * 8192).floor();
    final y = ((1 - p.y / WEB_MERCATOR_MAX_EXTENT_METERS) * 8192).floor();
    final bytes = await a.raw(
      14,
      x,
      y,
      client,
      Uri.parse('http://127.0.0.1:${server.port}/test.pmtiles'),
    );
    expect(length, greaterThan(0));
    expect(length, lessThan(data.lengthInBytes));
    expect(gzip.decode(bytes!), a.getTile(14, x, y));
  });
}
