import 'map/map_camera_position_base.dart';
import 'map/map_view_state.dart';
import 'features/geo_point.dart';

typedef OnMapLoadedHandler = void Function(MapViewStateInterface<Object?>);
typedef OnMapInitializedHandler = void Function();
typedef OnCameraMoveHandler = void Function(MapCameraPosition);
typedef OnMapEventHandler = void Function(GeoPoint);
