import 'dart:async';

class OverlayAddParams<StateType> {
  const OverlayAddParams({required this.state});
  final StateType state;
}

class OverlayChangeParams<EntityType> {
  const OverlayChangeParams({required this.current, required this.prev});
  final EntityType current;
  final EntityType prev;
}

abstract class OverlayRendererInterface<ActualType, StateType, EntityType> {
  FutureOr<List<ActualType?>> onAdd(List<OverlayAddParams<StateType>> data);
  FutureOr<List<ActualType?>> onChange(
      List<OverlayChangeParams<EntityType>> data);
  FutureOr<void> onRemove(List<EntityType> data);
  FutureOr<void> onPostProcess();
}
