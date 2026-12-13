import 'package:flatter_sdk_core/flatter_sdk_core.dart';

class MarkerCluster {
  const MarkerCluster({required this.count, required this.markerIds});

  final int count;
  final List<String> markerIds;

  @override
  bool operator ==(Object other) =>
      other is MarkerCluster &&
      other.count == count &&
      _listEquals(other.markerIds, markerIds);

  @override
  int get hashCode => Object.hash(count, Object.hashAll(markerIds));

  @override
  String toString() => 'MarkerCluster(count=$count, markerIds=$markerIds)';
}

class MarkerClusterDebugInfo {
  const MarkerClusterDebugInfo({
    required this.id,
    required this.center,
    required this.radiusMeters,
    required this.count,
    required this.cellX,
    required this.cellY,
    this.hullPoints = const [],
  });

  final String id;
  final GeoPointInterface center;
  final double radiusMeters;
  final int count;
  final int cellX;
  final int cellY;
  final List<GeoPointInterface> hullPoints;

  @override
  bool operator ==(Object other) =>
      other is MarkerClusterDebugInfo &&
      other.id == id &&
      other.center == center &&
      other.radiusMeters == radiusMeters &&
      other.count == count &&
      other.cellX == cellX &&
      other.cellY == cellY &&
      _listEquals(other.hullPoints, hullPoints);

  @override
  int get hashCode => Object.hash(
    id,
    center,
    radiusMeters,
    count,
    cellX,
    cellY,
    Object.hashAll(hullPoints),
  );
}

/// A leg polyline of an open spiderfy fan, connecting the cluster marker
/// ([start]) to one fanned-out member marker ([end]).
class SpiderfyLeg {
  const SpiderfyLeg({required this.id, required this.start, required this.end});

  final String id;
  final GeoPointInterface start;
  final GeoPointInterface end;

  @override
  bool operator ==(Object other) =>
      other is SpiderfyLeg &&
      other.id == id &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(id, start, end);
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
