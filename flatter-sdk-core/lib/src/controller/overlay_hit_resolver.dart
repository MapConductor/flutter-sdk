import '../features/geo_point.dart';
import 'overlay_controller_interface.dart';
import 'overlay_kind.dart';

abstract final class OverlayHitResolver {
  static const CANONICAL_ORDER = [
    OverlayKind.Circle,
    OverlayKind.GroundImage,
    OverlayKind.Polyline,
    OverlayKind.Polygon,
  ];

  static T? firstHit<T extends Object>(
    List<OverlayControllerInterface<Object?, Object?>> controllers,
    T? Function(SlottedOverlayController<Object?, Object?>) probe, {
    List<OverlayKind> order = CANONICAL_ORDER,
  }) {
    final slotted =
        controllers.whereType<SlottedOverlayController<Object?, Object?>>();
    for (final kind in order) {
      for (final controller in slotted) {
        if (controller.kind != kind) continue;
        final hit = probe(controller);
        if (hit != null) return hit;
      }
    }
    return null;
  }

  static OverlayHit? resolve(
          List<OverlayControllerInterface<Object?, Object?>> controllers,
          GeoPointInterface position,
          {List<OverlayKind> order = CANONICAL_ORDER}) =>
      firstHit(controllers, (controller) => controller.resolveTap(position),
          order: order);
}

class OverlayHit {
  const OverlayHit(this.kind, this.clicked, this._deliver);

  final OverlayKind kind;
  final GeoPointInterface clicked;
  final void Function() _deliver;

  void dispatch() => _deliver();
}
