import '../features/geo_point.dart';
import 'overlay_hit_resolver.dart';
import 'overlay_kind.dart';

abstract class OverlayControllerInterface<StateType, EntityType> {
  int get zIndex;

  Future<void> add(List<StateType> data);
  Future<void> update(StateType state);
  Future<void> clear();
  EntityType? find(GeoPointInterface position);

  bool has(String id) => false;
  void setClickListenerAny(Object? listener) {}
  void destroy();
}

abstract class SlottedOverlayController<StateType, EntityType>
    extends OverlayControllerInterface<StateType, EntityType> {
  OverlayKind get kind;
  OverlayHit? resolveTap(GeoPointInterface position);
}
