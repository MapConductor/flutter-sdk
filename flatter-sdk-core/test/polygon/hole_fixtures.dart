import 'package:flatter_sdk_core/flatter_sdk_core.dart';

typedef Ring = List<GeoPointInterface>;
const p = GeoPoint.fromLatLong;
Ring rect(double s, double w, double n, double e) =>
    [p(s, w), p(s, e), p(n, e), p(n, w)];
final outer = rect(0, 0, 10, 10), hole = rect(4, 4, 6, 6);
final disjoint = [rect(1, 1, 3, 3), rect(6, 6, 8, 8)];
final world = [
  p(85, 90),
  p(85, .1),
  p(85, -90),
  p(85, -179.9),
  p(0, -179.9),
  p(-85, -179.9),
  p(-85, -90),
  p(-85, .1),
  p(-85, 90),
  p(-85, 179.9),
  p(0, 179.9),
  p(85, 179.9)
];
Ring sapporo([double drift = 0]) => [
      p(43.10086924222251, 141.35290903949243 + drift),
      p(43.04444342582366, 141.4118953480885 + drift),
      p(43.05060149394299, 141.30656265416695 + drift)
    ];
double maxStep(Ring r) => [
      for (final (i, a) in r.indexed)
        (a.longitude - r[(i + 1) % r.length].longitude).abs()
    ].reduce((a, b) => a > b ? a : b);
bool inside(Ring ring, double lat, double lng) {
  var count = 0;
  var a = ring.last;
  for (final b in ring) {
    if ((a.latitude > lat) != (b.latitude > lat) &&
        lng <
            a.longitude +
                (lat - a.latitude) *
                    (b.longitude - a.longitude) /
                    (b.latitude - a.latitude)) count++;
    a = b;
  }
  return count.isOdd;
}
