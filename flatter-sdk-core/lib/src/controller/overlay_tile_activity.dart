import '../shapetile/tile_activity.dart';
import 'base_map_view_controller.dart';
import 'overlay_kind.dart';

/// Whether each tiler of [kind] on this map is busy -- taking a list or
/// drawing tiles -- for the collections' onAddStart / onAddEnd. Empty for a
/// kind without tiles.
extension OverlayTileActivity on BaseMapViewController {
  List<TileActivity> overlayTileActivity(OverlayKind kind) => switch (kind) {
        OverlayKind.Circle => circleTilers().map((it) => it.activity).toList(),
        OverlayKind.Polyline =>
          polylineTilers().map((it) => it.activity).toList(),
        OverlayKind.Polygon =>
          polygonTilers().map((it) => it.activity).toList(),
        _ => <TileActivity>[],
      };
}
