import '../controller/native_overlay_controller.dart';
import '../controller/overlay_hit_resolver.dart';
import '../controller/overlay_kind.dart';
import '../features/geo_point.dart';
import 'ground_image.dart';
import 'ground_image_entity.dart';
import 'ground_image_manager.dart';
import 'ground_image_overlay_renderer_interface.dart';

class GroundImageController<ActualGroundImage> extends NativeOverlayController<
    GroundImageState,
    GroundImageEntityInterface<ActualGroundImage>,
    ActualGroundImage> {
  GroundImageController(
      {required this.groundImageManager, required this.renderer});

  final GroundImageManagerInterface<ActualGroundImage> groundImageManager;
  final GroundImageOverlayRendererInterface<ActualGroundImage> renderer;

  @override
  GroundImageOverlayRendererInterface<ActualGroundImage> get nativeRenderer =>
      renderer;

  @override
  final zIndex = 2;
  @override
  final kind = OverlayKind.GroundImage;

  OnGroundImageEventHandler? clickListener;

  void dispatchClick(GroundImageEvent event) {
    event.state.onClick?.call(event);
    clickListener?.call(event);
  }

  @override
  void setClickListenerAny(Object? listener) =>
      clickListener = listener is OnGroundImageEventHandler ? listener : null;

  @override
  GroundImageEntityInterface<ActualGroundImage>? find(
          GeoPointInterface position) =>
      groundImageManager.find(position);

  @override
  OverlayHit? resolveTap(GeoPointInterface position) {
    final entity = find(position);
    if (entity == null) return null;
    return OverlayHit(
        kind,
        position,
        () => dispatchClick(
              GroundImageEvent(
                  state: entity.state, clicked: GeoPoint.from(position)),
            ));
  }

  @override
  Iterable<GroundImageEntityInterface<ActualGroundImage>> allEntities() =>
      groundImageManager.allEntities();
  @override
  GroundImageEntityInterface<ActualGroundImage>? getEntity(String id) =>
      groundImageManager.getEntity(id);
  @override
  void registerEntity(GroundImageEntityInterface<ActualGroundImage> entity) =>
      groundImageManager.registerEntity(entity);
  @override
  void removeEntity(String id) => groundImageManager.removeEntity(id);
  @override
  void clearEntities() => groundImageManager.clear();
  @override
  GroundImageState stateOf(
          GroundImageEntityInterface<ActualGroundImage> entity) =>
      entity.state;
  @override
  Object fingerprintOfState(GroundImageState state) => state.fingerPrint();
  @override
  Object fingerprintOfEntity(
          GroundImageEntityInterface<ActualGroundImage> entity) =>
      entity.fingerPrint;
  @override
  ActualGroundImage actualOf(
          GroundImageEntityInterface<ActualGroundImage> entity) =>
      entity.groundImage;
  @override
  GroundImageEntityInterface<ActualGroundImage> createEntity(
          GroundImageState state, ActualGroundImage actual) =>
      GroundImageEntity(state: state, groundImage: actual);
}
