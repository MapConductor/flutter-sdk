import 'dart:math' as math;
import '../features/geo_point.dart';
import '../marker/marker.dart';
import '../projection/projected_point.dart';
import '../projection/projection_interface.dart';
import '../projection/web_mercator.dart';
import '../spherical/spherical.dart' show toDegrees, toRadians;
import 'hex_geocell_interface.dart';

enum Direction6 {
  Right(1, 0),
  RightUp(1, -1),
  LeftUp(0, -1),
  Left(-1, 0),
  LeftDown(-1, 1),
  RightDown(0, 1);

  const Direction6(this.deltaQ, this.deltaR);
  final int deltaQ;
  final int deltaR;
}

class HexCoord {
  const HexCoord({required this.q, required this.r, this.depth = 0});

  final int q;
  final int r;
  final int depth;
  int get s => -q - r;

  List<HexCoord> neighbors() => [
        for (final direction in Direction6.values)
          HexCoord(
              q: q + direction.deltaQ, r: r + direction.deltaR, depth: depth),
      ];

  @override
  String toString() => 'H${q}_${r}_$depth';

  @override
  bool operator ==(Object other) =>
      other is HexCoord && q == other.q && r == other.r && depth == other.depth;

  @override
  int get hashCode => Object.hash(q, r, depth);
}

class HexCell {
  const HexCell(
      {required this.coord,
      required this.centerLatLng,
      required this.centerXY,
      required this.id});

  final HexCoord coord;
  final GeoPointInterface centerLatLng;
  final ProjectedPoint centerXY;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is HexCell &&
      coord == other.coord &&
      centerLatLng == other.centerLatLng &&
      centerXY == other.centerXY &&
      id == other.id;

  @override
  int get hashCode => Object.hash(coord, centerXY, id);

  String idPrefix(int levels) {
    final parts = id.split('_');
    final end = levels + 1;
    return parts
        .take(math.max(0, end < 0 ? parts.length + end : end))
        .join('_');
  }
}

class IdentifiedHexCell {
  const IdentifiedHexCell({required this.id, required this.cell});

  final String id;
  final HexCell cell;

  @override
  bool operator ==(Object other) =>
      other is IdentifiedHexCell && id == other.id && cell == other.cell;

  @override
  int get hashCode => Object.hash(id, cell);
}

class HexGeocell implements HexGeocellInterface {
  const HexGeocell({required this.projection, this.baseHexSideLength = 1000});

  static HexGeocellInterface defaultGeocell() =>
      HexGeocell(projection: WebMercator, baseHexSideLength: 100000);

  @override
  final ProjectionInterface projection;
  @override
  final int baseHexSideLength;

  double _sideLength(double latitude, double zoom) =>
      (baseHexSideLength * (1 / math.pow(2, zoom))) /
      math.max(math.cos(toRadians(latitude)), 0.01);

  HexCoord latLngToHexCoord(
      {required GeoPointInterface position, required double zoom}) {
    final side = _sideLength(position.latitude, zoom);
    final offset = projection.project(position);
    final q = (2 / 3) * (offset.x / side);
    final r = ((-1 / 3) * offset.x + (math.sqrt(3) / 3) * offset.y) / side;
    final s = -q - r;

    // Match Kotlin roundToInt's positive-infinity tie break.
    int round(double value) {
      if (value.isNaN) throw ArgumentError.value(value, 'value');
      if (value >= 2147483647) return 2147483647;
      if (value <= -2147483648) return -2147483648;
      final lower = value.floor();
      return value - lower < 0.5 ? lower : lower + 1;
    }

    var roundedQ = round(q);
    var roundedR = round(r);
    final roundedS = round(s);
    final deltaQ = (roundedQ - q).abs();
    final deltaR = (roundedR - r).abs();
    final deltaS = (roundedS - s).abs();
    if (deltaQ > deltaR && deltaQ > deltaS) {
      roundedQ = -roundedR - roundedS;
    } else if (deltaR > deltaS) {
      roundedR = -roundedQ - roundedS;
    }
    return HexCoord(q: roundedQ, r: roundedR);
  }

  HexCell latLngToHexCell(
      {required GeoPointInterface position, required double zoom}) {
    final coord = latLngToHexCoord(position: position, zoom: zoom);
    final center =
        hexToLatLngCenter(coord: coord, latHint: position.latitude, zoom: zoom);
    return HexCell(
        coord: coord,
        centerLatLng: center,
        centerXY: projection.project(center),
        id: hexToCellId(coord: coord, zoom: zoom));
  }

  ProjectedPoint _center(HexCoord coord, double side) => ProjectedPoint(
        side * (1.5 * coord.q),
        side * (math.sqrt(3) * (coord.r + coord.q / 2)),
      );

  @override
  GeoPointInterface hexToLatLngCenter({
    required HexCoord coord,
    required double latHint,
    required double zoom,
  }) =>
      projection.unproject(_center(coord, _sideLength(latHint, zoom)));

  @override
  String hexToCellId({required HexCoord coord, required double zoom}) =>
      'H${coord.q}_${coord.r}_Z${zoom.truncate()}';

  List<GeoPointInterface> hexToPolygonLatLng(
      {required HexCoord coord,
      required double latHint,
      required double zoom}) {
    final side = _sideLength(latHint, zoom);
    final center = _center(coord, side);
    final radius = 2 * side / math.sqrt(3);
    return List.generate(6, (i) {
      final angle = toRadians(60.0 * i - 30);
      return projection.unproject(ProjectedPoint(
        center.x + radius * math.cos(angle),
        center.y + radius * math.sin(angle),
      ));
    });
  }

  HexCell enclosingCellOf(
      {required List<MarkerState> points, required double zoom}) {
    final iterator = points.iterator;
    if (!iterator.moveNext())
      throw ArgumentError('Points list cannot be empty');
    final first = iterator.current.position;
    if (!iterator.moveNext())
      return latLngToHexCell(position: first, zoom: zoom);

    var x = 0.0;
    var y = 0.0;
    var z = 0.0;
    var count = 0;
    void accumulate(GeoPointInterface point) {
      final lat = toRadians(point.latitude);
      final lng = toRadians(point.longitude);
      x += math.cos(lat) * math.cos(lng);
      y += math.cos(lat) * math.sin(lng);
      z += math.sin(lat);
      count++;
    }

    accumulate(first);
    do {
      accumulate(iterator.current.position);
    } while (iterator.moveNext());
    x /= count;
    y /= count;
    z /= count;
    return latLngToHexCell(
      position: GeoPoint.fromLatLong(
          toDegrees(math.atan2(z, math.sqrt(x * x + y * y))),
          toDegrees(math.atan2(y, x))),
      zoom: zoom,
    );
  }

  @override
  Set<IdentifiedHexCell> hexCellsForPointsWithId({
    required List<MarkerState> points,
    required double zoom,
  }) {
    return {
      for (final point in points)
        IdentifiedHexCell(
            id: point.id,
            cell: latLngToHexCell(position: point.position, zoom: zoom)),
    };
  }

  @override
  int hexDistance({required HexCoord a, required HexCoord b}) =>
      ((a.q - b.q).abs() + (a.r - b.r).abs() + (a.s - b.s).abs()) ~/ 2;

  @override
  List<HexCoord> hexRange({required HexCoord center, required int radius}) => [
        for (var dq = -radius; dq <= radius; dq++)
          for (var dr = math.max(-radius, -dq - radius);
              dr <= math.min(radius, -dq + radius);
              dr++)
            HexCoord(q: center.q + dq, r: center.r + dr, depth: center.depth),
      ];
}
