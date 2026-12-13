import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shared_vectors.dart';

void main() {
  test('Marker grid matches the shared geocell vectors', () {
    final vectors = fixture('geocell-expected').toList();
    expect(vectors, isNotEmpty);
    for (final row in vectors) {
      double numAt(int index) => double.parse(row[index]);
      int intAt(int index) => int.parse(row[index]);
      final actual = switch (row.first) {
        'geocell' => MarkerGrid.geocell(numAt(1), numAt(2), intAt(3)),
        'level' =>
          MarkerGrid.levelForSeparation(numAt(1))?.toString() ?? 'none',
        'cell' => '${MarkerGrid.latCell(numAt(1), intAt(3))},'
            '${MarkerGrid.lonCell(numAt(2), intAt(3))}',
        'qlevel' => MarkerGrid.queryLevel(numAt(1), numAt(2)).toString(),
        'colwalk' => switch (MarkerGrid.columnWalk(
            numAt(1),
            MarkerGrid.eastwardSpan(numAt(1), numAt(2)),
            intAt(3),
          )) {
            (:final start, :final count) => '$start,$count',
          },
        'morton' => MarkerGrid.morton(intAt(1), intAt(2), intAt(3)).toString(),
        _ => throw StateError(row.first),
      };
      expect(actual, row.last, reason: row.join('|'));
    }
  });
}
