import 'dart:math';
import '../features/geo_point.dart';

typedef _Vec = Point<double>;
typedef _Edge = ({_Vec a, _Vec b});
typedef _Ring = List<_Vec>;
const _q = 1e-9, _eps = 1e-12, _meetPad = 4e-6, _clearanceCap = 2e-5;

double _quantize(double x) => (x / _q + .5).floor() * _q;
_Vec _snap(_Vec p) => _Vec(_quantize(p.x), _quantize(p.y));
double _dot(_Vec a, _Vec b) => a.x * b.x + a.y * b.y;
double _cross(_Vec a, _Vec b) => a.x * b.y - a.y * b.x;
double _signedArea(_Ring ring) {
  double area = 0;
  for (var i = 0; i < ring.length; i++)
    area += _cross(ring[i], ring[(i + 1) % ring.length]);
  return area / 2;
}

/// Planar union in local longitude/latitude coordinates. Preserve the original
/// rings when the input is degenerate or no reconstruction is needed.
List<List<GeoPointInterface>> unionHoleRings(
    List<List<GeoPointInterface>> holes) {
  if (holes.length < 2) return holes;
  try {
    final points = holes
        .expand((h) => h)
        .where((p) => p.latitude.isFinite && p.longitude.isFinite);
    if (points.isEmpty) return holes;
    final origin = _Vec(points.first.longitude, points.first.latitude);
    final rings = [for (final hole in holes) _toRing(hole, origin)]
      ..removeWhere((r) => r.length < 3);
    if (rings.length < 2) return holes;
    final edges = <_Edge>[], owner = <int>[];
    for (final (k, ring) in rings.indexed) {
      for (final (i, a) in ring.indexed) {
        edges.add((a: a, b: ring[(i + 1) % ring.length]));
        owner.add(k);
      }
    }
    final grid = _EdgeGrid(edges, _meetPad);
    final bounds = rings.map(_bounds).toList();
    if (rings.length == holes.length &&
        _holesAreDisjoint(rings, bounds, edges, owner, grid)) {
      if (!rings.any((r) => _signedArea(r) > 0)) return holes;
      return [
        for (final (i, hole) in holes.indexed)
          _signedArea(rings[i]) > 0 ? hole.reversed.toList() : hole
      ];
    }
    final split = _splitEdges(edges, grid);
    if (split.isEmpty) return holes;
    final merged = _traceRings(_classifyBoundary(split, rings, bounds));
    if (merged.isEmpty) return holes;
    return [
      for (final ring in merged)
        [
          for (final p in _signedArea(ring) > 0 ? ring.reversed : ring)
            GeoPoint.fromLatLong(p.y + origin.y, p.x + origin.x)
        ]
    ];
  } on UnsupportedError {
    return holes;
  } on ArgumentError {
    return holes;
  }
}

_Ring _toRing(List<GeoPointInterface> hole, _Vec origin) {
  final ring = <_Vec>[];
  for (final p in hole) {
    if (!p.longitude.isFinite || !p.latitude.isFinite) continue;
    final v = _snap(_Vec(p.longitude, p.latitude) - origin);
    if (ring.isEmpty || ring.last != v) ring.add(v);
  }
  if (ring.length > 1 && ring.last == ring.first) ring.removeLast();
  return ring;
}

Rectangle<double> _bounds(_Ring r) {
  var box = Rectangle<double>.fromPoints(r.first, r.first);
  for (final v in r) box = box.boundingBox(Rectangle<double>.fromPoints(v, v));
  return box;
}

// Index both the intersection pass and the local boundary probes.
class _EdgeGrid {
  final Map<int, List<int>> cells = {};
  final int side;
  final Rectangle<double> bounds;
  _EdgeGrid(List<_Edge> edges, double pad)
      : side = sqrt(edges.length).ceil().clamp(1, 1024),
        bounds = _bounds([
          for (final e in edges) ...[e.a, e.b]
        ]) {
    for (final (i, e) in edges.indexed) {
      for (final k in _keys(e, pad)) (cells[k] ??= []).add(i);
    }
  }
  Iterable<int> _keys(_Edge e, double pad) sync* {
    int cell(double x, double origin, double width) =>
        ((x - origin) / (width > 0 ? width / side : 1))
            .floor()
            .clamp(0, side - 1);
    final x0 = cell(min(e.a.x, e.b.x) - pad, bounds.left, bounds.width);
    final x1 = cell(max(e.a.x, e.b.x) + pad, bounds.left, bounds.width);
    final y0 = cell(min(e.a.y, e.b.y) - pad, bounds.top, bounds.height);
    final y1 = cell(max(e.a.y, e.b.y) + pad, bounds.top, bounds.height);
    for (int x = x0; x <= x1; x++)
      for (int y = y0; y <= y1; y++) yield x * side + y;
  }

  Set<int> near(_Edge e, double pad) =>
      {for (final k in _keys(e, pad)) ...?cells[k]};
}

bool _pointInRing(_Vec p, _Ring r) {
  var inside = false;
  var b = r.last;
  for (final a in r) {
    if ((a.y > p.y) != (b.y > p.y) &&
        p.x < a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x)) inside = !inside;
    b = a;
  }
  return inside;
}

bool _holesAreDisjoint(List<_Ring> rings, List<Rectangle<double>> boxes,
    List<_Edge> edges, List<int> owner, _EdgeGrid grid) {
  for (final (i, r) in rings.indexed) {
    for (final (j, b) in boxes.indexed) {
      if (i != j && b.containsPoint(r.first) && _pointInRing(r.first, rings[j]))
        return false;
    }
  }
  for (final (i, e) in edges.indexed) {
    for (final j in grid.near(e, _meetPad)) {
      if (j > i &&
          owner[i] != owner[j] &&
          _intersectionPoints(e, edges[j]).isNotEmpty) return false;
    }
  }
  return true;
}

List<_Vec> _intersectionPoints(_Edge a, _Edge b) {
  final r = a.b - a.a, s = b.b - b.a, qp = b.a - a.a;
  final rs = _cross(r, s), qr = _cross(qp, r);
  if (rs.abs() < _eps) {
    final rr = _dot(r, r);
    if (qr.abs() >= _eps || rr < _eps) return [];
    final t0 = _dot(qp, r) / rr, t1 = _dot(b.b - a.a, r) / rr;
    final lo = max(0.0, min(t0, t1)), hi = min(1.0, max(t0, t1));
    if (lo > hi + _eps) return [];
    return [a.a + r * lo, if (hi > lo + _eps) a.a + r * hi];
  }
  final t = _cross(qp, s) / rs, u = qr / rs;
  if (t < -_eps || t > 1 + _eps || u < -_eps || u > 1 + _eps) return [];
  return [a.a + r * t.clamp(0.0, 1.0)];
}

List<_Edge> _splitEdges(List<_Edge> edges, _EdgeGrid grid) {
  final result = <_Edge>[];
  for (final (i, e) in edges.indexed) {
    final dir = e.b - e.a, lenSq = _dot(dir, dir);
    if (lenSq < _eps) continue;
    final params = <_Vec, double>{};
    void add(_Vec p) {
      final t = (_dot(p - e.a, dir) / lenSq).clamp(0.0, 1.0);
      params[_snap(e.a + dir * t)] = t;
    }

    add(e.a);
    add(e.b);
    for (final j in grid.near(e, _meetPad)) {
      if (i != j) _intersectionPoints(e, edges[j]).forEach(add);
    }
    final points = params.keys.toList()
      ..sort((a, b) => params[a]!.compareTo(params[b]!));
    for (int k = 1; k < points.length; k++)
      result.add((a: points[k - 1], b: points[k]));
  }
  return result;
}

double _clearance(_Vec p, List<_Edge> edges, _EdgeGrid grid) {
  double best = _clearanceCap;
  for (final j in grid.near((a: p, b: p), best)) {
    final e = edges[j], d = e.b - e.a;
    final t = (_dot(p - e.a, d) / _dot(d, d)).clamp(0.0, 1.0);
    final distance = p.distanceTo(e.a + d * t);
    if (distance > _eps && distance < best) best = distance;
  }
  return best;
}

List<_Edge> _classifyBoundary(
    List<_Edge> edges, List<_Ring> rings, List<Rectangle<double>> boxes) {
  final grid = _EdgeGrid(edges, 0), boundary = <_Edge>{};
  bool covered(_Vec p) {
    for (final (i, b) in boxes.indexed) {
      if (p.y >= b.top && p.y < b.bottom && _pointInRing(p, rings[i]))
        return true;
    }
    return false;
  }

  for (final e in edges) {
    final d = e.b - e.a, len = d.magnitude;
    if (len < _eps) continue;
    final mid = e.a + d * .5;
    final offset = min(len * .25, _clearance(mid, edges, grid) * .5);
    final normal = _Vec(-d.y / len, d.x / len) * offset;
    final left = covered(mid + normal), right = covered(mid - normal);
    if (left != right) boundary.add(left ? e : (a: e.b, b: e.a));
  }
  return boundary.toList();
}

List<_Ring> _traceRings(List<_Edge> edges) {
  final starts = <_Vec, List<int>>{};
  for (final (i, e) in edges.indexed) (starts[e.a] ??= []).add(i);
  final used = <int>{}, rings = <_Ring>[];
  for (int i = 0; i < edges.length; i++) {
    if (used.contains(i)) continue;
    final ring = <_Vec>[];
    var current = i;
    while (current >= 0 && used.add(current)) {
      final e = edges[current];
      ring.add(e.a);
      current = _nextEdge(e, edges, starts[e.b] ?? const [], used);
    }
    if (ring.length >= 3) rings.add(ring);
  }
  return rings;
}

int _nextEdge(_Edge e, List<_Edge> edges, List<int> candidates, Set<int> used) {
  final back = atan2(e.a.y - e.b.y, e.a.x - e.b.x);
  int best = -1;
  double bestAngle = double.infinity;
  for (final i in candidates) {
    if (used.contains(i)) continue;
    final out = edges[i];
    var angle = (back - atan2(out.b.y - out.a.y, out.b.x - out.a.x)) % (2 * pi);
    if (angle < 1e-9) angle += 2 * pi;
    if (angle < bestAngle) {
      bestAngle = angle;
      best = i;
    }
  }
  return best;
}
