import 'map_view_holder_interface.dart';

abstract class StaticHolder<ValueType> {
  final _holders = <String, ValueType>{};
  bool has(String id) => _holders.containsKey(id);
  ValueType? get(String id) => _holders[id];
  void set(String id, ValueType viewHolder) {
    _holders[id] = viewHolder;
  }

  void remove(String id) {
    _holders.remove(id);
  }

  void clearAll() => _holders.clear();
}

abstract class MapViewHolderStoreBaseAsync<V, M, O>
    extends StaticHolder<MapViewHolderInterface<V, M>> {
  Future<MapViewHolderInterface<V, M>> getOrCreate(
      {required Object context, required String id, required O options});
}
