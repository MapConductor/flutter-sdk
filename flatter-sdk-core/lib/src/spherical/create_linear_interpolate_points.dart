import '../features/geo_point.dart';
import 'create_interpolate_points.dart';
import 'planar.dart';

List<GeoPointInterface> densifyAlongStraightLine(List<GeoPointInterface> points,
        // Maximum segment length in metres.
        [double maxSegmentLength = 10000.0]) =>
    densifyPath(points, maxSegmentLength, Planar.interpolate);
