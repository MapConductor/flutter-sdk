import 'dart:async';

class OverlayAddParams<StateType> {
  const OverlayAddParams({required this.state});
  final StateType state;
}

class OverlayRendererInterfaceChangeParamsInterface<EntityType> {
  const OverlayRendererInterfaceChangeParamsInterface({required this.current, required this.prev});
  final EntityType current;
  final EntityType prev;
}

abstract class OverlayRendererInterface<ActualType, StateType, EntityType> {
  FutureOr<List<ActualType?>> onAdd(List<OverlayAddParams<StateType>> data);
  FutureOr<List<ActualType?>> onChange(
      List<OverlayRendererInterfaceChangeParamsInterface<EntityType>> data);
  FutureOr<void> onRemove(List<EntityType> data);
  FutureOr<void> onPostProcess();
}
