import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:mapconductor_examples/main.dart';
import 'package:mapconductor_examples/offline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('area selection accepts reversed corners, limits large areas and serves only cached tiles', () async {
    final area = AreaPackage(fixture: true);
    final keys = AreaPackage.keys(sw, ne).toList();
    expect(AreaPackage.keys(ne, sw).toList(), keys);
    expect(keys.toSet(), hasLength(keys.length));
    await area.save(ne, sw, (_) {});
    expect(area.length, keys.length);
    for (final key in keys) {
      expect(area.tile(key), isNotNull);
    }
    expect(area.tile('1/0/0'), isNull);
    await expectLater(
      area.save(sw, const GeoPoint.fromLatLong(70, 170), (_) {}),
      throwsStateError,
    );
    expect(area.length, keys.length);
  });
}
