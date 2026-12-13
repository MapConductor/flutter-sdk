import '../features/geo_point.dart';
import 'ground_image_entity.dart';

abstract interface class GroundImageManagerInterface<ActualGroundImage> {
  void registerEntity(GroundImageEntityInterface<ActualGroundImage> entity);
  GroundImageEntityInterface<ActualGroundImage>? removeEntity(String id);
  GroundImageEntityInterface<ActualGroundImage>? getEntity(String id);
  bool hasEntity(String id);
  List<GroundImageEntityInterface<ActualGroundImage>> allEntities();
  void clear();
  GroundImageEntityInterface<ActualGroundImage>? find(
      GeoPointInterface position);
}

class GroundImageManager<ActualGroundImage>
    implements GroundImageManagerInterface<ActualGroundImage> {
  final _entities = <String, GroundImageEntityInterface<ActualGroundImage>>{};

  @override
  void registerEntity(GroundImageEntityInterface<ActualGroundImage> entity) =>
      _entities[entity.state.id] = entity;
  @override
  GroundImageEntityInterface<ActualGroundImage>? removeEntity(String id) =>
      _entities.remove(id);
  @override
  GroundImageEntityInterface<ActualGroundImage>? getEntity(String id) =>
      _entities[id];
  @override
  bool hasEntity(String id) => _entities.containsKey(id);
  @override
  List<GroundImageEntityInterface<ActualGroundImage>> allEntities() =>
      _entities.values.toList();
  @override
  void clear() => _entities.clear();

  @override
  GroundImageEntityInterface<ActualGroundImage>? find(
      GeoPointInterface position) {
    for (final entity in _entities.values) {
      if (entity.state.clickable && entity.state.bounds.contains(position))
        return entity;
    }
    return null;
  }
}
