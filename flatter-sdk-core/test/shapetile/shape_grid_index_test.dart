import 'dart:math' as math;

import 'package:flatter_sdk_core/src/shapetile/shape_grid_index.dart';
import 'package:flatter_sdk_core/src/shapetile/shape_tile_storage.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> bruteForce(List<List<double>?> boxes, double minX, double minY,
        double maxX, double maxY) =>
    [
      for (var i = 0; i < boxes.length; i++)
        if (boxes[i] case final box?
            when box[0] <= maxX &&
                box[2] >= minX &&
                box[1] <= maxY &&
                box[3] >= minY)
          i,
    ];

void main() {
  test('wide queries use occupied groups rather than scanning every shape', () {
    final boxes = List.generate(4096, (i) {
      final x = (i % 64 + 0.5) / 64;
      final y = (i ~/ 64 + 0.5) / 64;
      return [x, y, x + 0.000001, y + 0.000001];
    });
    final index = ShapeGridIndex.build(boxes.length, (i) => boxes[i]);
    var inspected = 0;
    final matches = index.query((i) {
      inspected++;
      return boxes[i];
    }, 0.1, 0.1, 0.1625, 0.1625);
    expect(matches, bruteForce(boxes, 0.1, 0.1, 0.1625, 0.1625));
    expect(inspected, lessThan(boxes.length ~/ 4));
  });

  test('mixed-sized shapes match brute force in draw order without duplicates',
      () {
    final random = math.Random(307);
    double between(double min, double max) =>
        min + random.nextDouble() * (max - min);
    final boxes = List.generate(4000, (i) {
      if (i % 17 == 0) return null;
      final x = between(-0.05, 1.05);
      final y = between(0, 1);
      final width = [0.00001, 0.001, 0.01, 0.25][i % 4];
      return [x, y, x + width, y + width];
    });
    final index = ShapeGridIndex.build(boxes.length, (i) => boxes[i]);
    expect(index.large, isNotEmpty);
    for (final zoom in [0, 2, 4, 8, 12, 18]) {
      for (var i = 0; i < 30; i++) {
        final x = between(-0.1, 1.1);
        final y = between(-0.1, 1.1);
        final size = 1 / (1 << zoom);
        expect(index.query((i) => boxes[i], x, y, x + size, y + size),
            bruteForce(boxes, x, y, x + size, y + size),
            reason: 'zoom=$zoom');
      }
    }
  });

  test('geometry reads follow storage order while results follow draw order',
      () {
    final keys = [0x800000, 0x010000, 0x010000, 0x0000ff];
    final order = StorageOrder.sortedBy(keys.length, (i) => keys[i]);
    expect(order.indexAt, [3, 1, 2, 0]);
    expect(order.positionOf, [3, 1, 2, 0]);
    const box = [0.4, 0.4, 0.5, 0.5];
    final index = ShapeGridIndex.build(keys.length, (_) => box, order: order);
    final reads = <int>[];
    expect(
        index.query((i) {
          reads.add(i);
          return box;
        }, 0.3, 0.3, 0.6, 0.6, order: order),
        [0, 1, 2, 3]);
    expect(reads, order.indexAt);
  });
}
