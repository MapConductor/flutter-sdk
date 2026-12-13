import 'package:flatter_marker_clustering/src/cluster_geometry.dart';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// クラスタ中心（凸包の面積重心）が、ごく近いマーカー同士でもずれないことを
/// 確かめる。android-sdk の ClusterGeometryCentroidTest と同じ配置。
void main() {
  final geometry = ClusterGeometry(HexGeocell.defaultGeocell());

  test('centroid of markers a few meters apart stays at their center', () {
    const lat = 35.681236;
    const lng = 139.767125;
    const d = 0.00002;
    final members = [
      MarkerState(position: const GeoPoint.fromLatLong(lat, lng), id: 'a'),
      MarkerState(position: const GeoPoint.fromLatLong(lat + d, lng), id: 'b'),
      MarkerState(position: const GeoPoint.fromLatLong(lat, lng + d), id: 'c'),
      MarkerState(
        position: const GeoPoint.fromLatLong(lat + d, lng + d),
        id: 'd',
      ),
    ];
    final hull = geometry.convexHullProjected(members);
    expect(hull.length, 4);
    final centroid = geometry.polygonCentroidProjected(hull);
    expect(centroid, isNotNull);
    final center = geometry.unproject(centroid!);
    expect(center.latitude, closeTo(lat + d / 2, 1e-8));
    expect(center.longitude, closeTo(lng + d / 2, 1e-8));
  });
}
