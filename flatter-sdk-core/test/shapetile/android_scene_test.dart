@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flatter_sdk_core/src/shapetile/gl_shape_scene.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'Android scene buffer reference including overlaps, holes and line depth',
      () {
    // Regenerate with sh tool/fixtures/gl_shape_scene.sh from flatter-sdk.
    final expected = jsonDecode(
            File('test/shapetile/gl_shape_scene.json').readAsStringSync())
        as Map<String, dynamic>;
    final scene = GlShapeScene(64)
      ..addCircle(10, 10, 3, 2, 0x809933FF, 0xFF113355, 0)
      ..addCircle(40, 40, 1, 1, -1, 0, 1)
      ..addCircle(-50, -50, 1, 1, -1, 0, 0)
      ..addPolygon([
        Float32List.fromList([4, 4, 24, 4, 24, 24, 4, 24]),
        Float32List.fromList([8, 8, 8, 12, 12, 8])
      ], fill: 0x77AA4422, outline: 0x99AABBCC, strokeWidth: 2)
      ..addLine(Float32List.fromList([1, 2, 4, 6, 4, 6]), 0x88773311, 3)
      ..addLineDot(24, 32, 2, -1)
      ..finish();
    for (final entry in {
      'fill': scene.fill,
      'stroke': scene.stroke,
      'fillCovers': scene.fillCovers,
      'strokeCovers': scene.strokeCovers,
      'circles': scene.circles,
      'lineVertices': scene.lineVertices
    }.entries) {
      final reference = (expected[entry.key] as List).cast<num>();
      expect(entry.value.size, reference.length, reason: entry.key);
      for (int i = 0; i < reference.length; i++) {
        expect(entry.value.data[i], closeTo(reference[i], 0.000003),
            reason: '${entry.key}[$i]');
      }
    }
    expect(scene.lineCount, 2);
    expect(scene.lineColors.data.take(scene.lineColors.size).toList(),
        expected['lineColors']);
    expect([
      for (final b in scene.batches)
        [
          for (final range in [
            b.fill,
            b.fillCovers,
            b.circles,
            b.stroke,
            b.strokeCovers
          ])
            [range.$1, range.$2]
        ]
    ], expected['batches']);
  });

  test('ordered circles share a batch; polygons request the batch fallback',
      () {
    final scene = GlShapeScene(64, orderedCircles: true);
    final buffer = scene.circles;
    for (int i = 0; i < 200; i++) {
      scene.addCircle(10, 10, 3, 1, -1, 0, 0);
    }
    expect(buffer.size, 200 * GlShapeScene.CIRCLE_FLOATS);
    expect(scene.finish().finish().batches.single.circles, (0, 200));
    expect(() => scene.addPolygon([], fill: 1, outline: 0, strokeWidth: 0),
        throwsA(isA<NeedsBatches>()));
  });

  test('float growth retains pairs and clear reuses the allocation', () {
    final buffer = Floats(0)
      ..add(4)
      ..add2(8, 12);
    expect(buffer.data.take(3), [4, 8, 12]);
    final data = buffer.data;
    buffer.clear();
    buffer.add2(1, 2);
    expect(buffer.size, 2);
    expect(buffer.data, same(data));
  });
}
