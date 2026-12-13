import 'dart:math';
import '../features/geo_point.dart';
import 'polygon_hole_split_helpers.dart';
import 'polygon_hole_piece_split.dart' show mirrorLngPoint;
import 'polygon_winding_utils.dart';

/// Join holes to the exterior for renderers that accept only one ring.
List<GeoPointInterface> bridgeHolesIntoSingleRing(List<GeoPointInterface> outer, List<List<GeoPointInterface>> holes,
    {double separation = 0}) {
  if (holes.isEmpty) return outer;
  final start = _buildRing(dropClosingPoint(outer), false);
  if (start == null) return outer;
  final queue = <_Node>[];
  for (final h in holes) {
    final node = _buildRing(dropClosingPoint(h), true);
    if (node != null) queue.add(_leftmost(node));
  }
  queue.sort(_compare);
  for (final h in queue) {
    final bridge = _findHoleBridge(h, start);
    if (bridge != null) _splitPolygon(bridge, h, separation);
  }
  return [for (final node in start.walk()) node.source];
}

List<GeoPointInterface> bridgeHolesIntoSingleRingWrapAware(List<GeoPointInterface> outer, List<List<GeoPointInterface>> holes,
    {double separation = 0}) {
  final west = bridgeHolesIntoSingleRing(outer, holes, separation: separation);
  final span = _maxAbsLngStep(west);
  if (span <= 180) return west;
  List<GeoPointInterface> mirror(List<GeoPointInterface> ring) => ring.map(mirrorLngPoint).toList();
  final east = mirror(bridgeHolesIntoSingleRing(
      mirror(outer), holes.map(mirror).toList(),
      separation: separation));
  return _maxAbsLngStep(east) < span ? east : west;
}

double _maxAbsLngStep(List<GeoPointInterface> ring) {
  double span = 0;
  for (final (i, p) in ring.indexed) {
    span =
        max(span, (p.longitude - ring[(i + 1) % ring.length].longitude).abs());
  }
  return span;
}

class _Node {
  _Node(this.source);
  final GeoPointInterface source;
  double get x => source.longitude;
  double get y => source.latitude;
  late _Node next, prev;
  void link(_Node other) {
    next = other;
    other.prev = this;
  }

  Iterable<_Node> walk() sync* {
    var p = this;
    do {
      yield p;
      p = p.next;
    } while (p != this);
  }
}

_Node? _buildRing(List<GeoPointInterface> points, bool wantClockwise) {
  if (points.length < 3) return null;
  final ordered = (polygonSignedArea(points) > 0) == wantClockwise
      ? points.reversed
      : points;
  final nodes = ordered.map(_Node.new).toList();
  for (final (i, p) in nodes.indexed) {
    p.link(nodes[(i + 1) % nodes.length]);
  }
  return nodes.first;
}

int _compare(_Node a, _Node b) =>
    a.x == b.x ? a.y.compareTo(b.y) : a.x.compareTo(b.x);
_Node _leftmost(_Node start) =>
    start.walk().reduce((a, b) => _compare(a, b) <= 0 ? a : b);

_Node? _findHoleBridge(_Node hole, _Node outerNode) {
  final hx = hole.x, hy = hole.y;
  var qx = double.negativeInfinity;
  _Node? candidate;
  for (final p in outerNode.walk()) {
    final n = p.next;
    if (hy <= p.y && hy >= n.y && n.y != p.y) {
      final x = p.x + (hy - p.y) * (n.x - p.x) / (n.y - p.y);
      if (x <= hx && x > qx) {
        qx = x;
        candidate = p.x < n.x ? p : n;
        if (x == hx) return candidate;
      }
    }
  }
  if (candidate == null) return null;
  var best = candidate;
  final mx = best.x, my = best.y;
  var tanMin = double.infinity;
  for (final p in candidate.walk()) {
    final inside = hy < my
        ? _pointInTriangle(hx, hy, mx, my, qx, hy, p.x, p.y)
        : _pointInTriangle(qx, hy, mx, my, hx, hy, p.x, p.y);
    if (hx > p.x && p.x >= mx && inside) {
      final slope = (hy - p.y).abs() / (hx - p.x);
      if (_locallyInside(p, hole) &&
          (slope < tanMin || slope == tanMin && p.x > best.x)) {
        best = p;
        tanMin = slope;
      }
    }
  }
  return best;
}

_Node _splitPolygon(_Node a, _Node b, double separation) {
  final dx = b.x - a.x, dy = b.y - a.y, len = sqrt(dx * dx + dy * dy);
  final offset = len > 0 ? separation / len : 0.0;
  _Node copy(_Node p) => _Node(separation > 0
      ? GeoPoint.fromLatLong(p.y + dx * offset, p.x - dy * offset)
      : p.source);
  final a2 = copy(a), b2 = copy(b), an = a.next, bp = b.prev;
  a.link(b);
  a2.link(an);
  b2.link(a2);
  bp.link(b2);
  return b2;
}

double _area(_Node p, _Node q, _Node r) =>
    (q.y - p.y) * (r.x - q.x) - (q.x - p.x) * (r.y - q.y);
bool _locallyInside(_Node a, _Node b) => _area(a.prev, a, a.next) < 0
    ? _area(a, b, a.next) >= 0 && _area(a, a.prev, b) >= 0
    : _area(a, b, a.prev) < 0 || _area(a, a.next, b) < 0;
bool _pointInTriangle(double ax, double ay, double bx, double by, double cx,
        double cy, double px, double py) =>
    (cx - px) * (ay - py) - (ax - px) * (cy - py) >= 0 &&
    (ax - px) * (by - py) - (bx - px) * (ay - py) >= 0 &&
    (bx - px) * (cy - py) - (cx - px) * (by - py) >= 0;
