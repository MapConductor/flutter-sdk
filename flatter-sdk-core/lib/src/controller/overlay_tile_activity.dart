import '../circle/circle_controller.dart';
import '../polygon/polygon_controller.dart';
import '../polyline/polyline_controller.dart';
import '../shapetile/tile_activity.dart';
import 'base_map_view_controller.dart';
import 'overlay_kind.dart';

extension OverlayTileActivity on BaseMapViewController {
  List<TileActivity> overlayTileActivity(OverlayKind kind) {
    final controllers = overlayControllersOf(kind);
    return switch (kind) {
      OverlayKind.Circle => controllers
          .whereType<CircleController<Object?>>()
          .map((c) => c.tiler?.activity),
      OverlayKind.Polyline => controllers
          .whereType<PolylineController<Object?>>()
          .map((c) => c.tiler?.activity),
      OverlayKind.Polygon => controllers
          .whereType<PolygonController<Object?>>()
          .map((c) => c.tiler?.activity),
      _ => const <TileActivity>[],
    }
        .whereType<TileActivity>()
        .toList();
  }
}
