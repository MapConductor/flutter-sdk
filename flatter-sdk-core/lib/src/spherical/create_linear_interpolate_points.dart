import '../features/geo_point.dart';
import 'create_interpolate_points.dart';
import 'planar.dart';

List<GeoPointInterface> densifyAlongStraightLine(
        List<GeoPointInterface> points, double maxSegmentLength) =>
    densifyPath(points, maxSegmentLength, Planar.interpolate);
