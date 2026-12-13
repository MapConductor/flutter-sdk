import '../features/geo_point.dart';
import 'projected_point.dart';

abstract interface class ProjectionInterface {
  ProjectedPoint project(GeoPointInterface position);
  GeoPointInterface unproject(ProjectedPoint point);
}
