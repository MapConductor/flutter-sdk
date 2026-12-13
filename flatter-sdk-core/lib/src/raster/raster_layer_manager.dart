import '../features/geo_point.dart';
import 'raster_layer_entity.dart';

abstract interface class RasterLayerManagerInterface<ActualLayer> {
  void registerEntity(RasterLayerEntityInterface<ActualLayer> entity);
  RasterLayerEntityInterface<ActualLayer>? removeEntity(String id);
  RasterLayerEntityInterface<ActualLayer>? getEntity(String id);
  bool hasEntity(String id);
  List<RasterLayerEntityInterface<ActualLayer>> allEntities();
  void clear();
  RasterLayerEntityInterface<ActualLayer>? find(GeoPointInterface position);
}

class RasterLayerManager<ActualLayer>
    implements RasterLayerManagerInterface<ActualLayer> {
  final _entities = <String, RasterLayerEntityInterface<ActualLayer>>{};

  @override
  void registerEntity(RasterLayerEntityInterface<ActualLayer> entity) =>
      _entities[entity.state.id] = entity;
  @override
  RasterLayerEntityInterface<ActualLayer>? removeEntity(String id) =>
      _entities.remove(id);
  @override
  RasterLayerEntityInterface<ActualLayer>? getEntity(String id) =>
      _entities[id];
  @override
  bool hasEntity(String id) => _entities.containsKey(id);
  @override
  List<RasterLayerEntityInterface<ActualLayer>> allEntities() =>
      _entities.values.toList();
  @override
  void clear() => _entities.clear();

  @override
  RasterLayerEntityInterface<ActualLayer>? find(GeoPointInterface position) =>
      null;
}
