import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import 'map_camera_position_base.dart';
import 'map_view_holder_interface.dart';
import 'dart:ui' show Offset, Size;

extension VisibleRegionBuilder on MapViewHolderInterface<Object?, Object?> {
  VisibleRegion? buildVisibleRegion({
    Size? size,
    double inset = 0,
    bool requireAllCorners = true,
  }) {
    final resolvedSize = size ?? viewportSizePx();
    if (resolvedSize == null) return null;
    final right = resolvedSize.width - inset;
    final bottom = resolvedSize.height - inset;
    final nearLeft = fromScreenOffsetSync(Offset(inset, bottom));
    final nearRight = fromScreenOffsetSync(Offset(right, bottom));
    final farLeft = fromScreenOffsetSync(Offset(inset, inset));
    final farRight = fromScreenOffsetSync(Offset(right, inset));
    final corners =
        [nearLeft, nearRight, farLeft, farRight].whereType<GeoPointInterface>();
    if (corners.isEmpty || (requireAllCorners && corners.length < 4))
      return null;

    final bounds = GeoRectBounds();
    for (final corner in corners) {
      bounds.extend(corner);
    }
    return VisibleRegion(
        bounds: bounds,
        nearLeft: nearLeft,
        nearRight: nearRight,
        farLeft: farLeft,
        farRight: farRight);
  }
}
