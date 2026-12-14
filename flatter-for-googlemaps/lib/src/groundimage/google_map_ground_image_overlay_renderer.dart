import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import '../geo_rect_bounds.dart';
import '../google_map_type_alias.dart';
import '../google_map_view_holder.dart';
import '../google_map_z_index.dart';

/// android-sdk の `GoogleMapGroundImageOverlayRenderer`。
///
/// A plugin ground overlay cannot change its image or bounds in place
/// (Android's `setImage` / `setPositionFromBounds`), so such a change
/// replaces the overlay with one of a new id.
class GoogleMapGroundImageOverlayRenderer
    extends AbstractGroundImageOverlayRenderer<GoogleMapActualGroundImage> {
  GoogleMapGroundImageOverlayRenderer({required this.holder});

  final GoogleMapViewHolder holder;
  static var _nextRevision = 0;

  GoogleMapObjectStore<gm.GroundOverlay> get _store =>
      holder.map.groundOverlays;

  static double _transparency(GroundImageState state) =>
      1.0 - state.opacity.clamp(0.0, 1.0);

  @override
  GoogleMapActualGroundImage? createGroundImage(GroundImageState state) {
    final bounds = state.bounds.toLatLngBounds();
    if (bounds == null || state.image.isEmpty) return null;
    final overlay = gm.GroundOverlay.fromBounds(
      groundOverlayId: gm.GroundOverlayId('${state.id}#${++_nextRevision}'),
      image: gm.BytesMapBitmap(
        state.image,
        bitmapScaling: gm.MapBitmapScaling.none,
      ),
      bounds: bounds,
      transparency: _transparency(state),
      // GroundImage の帯（タイルの上、ポリゴンの下）。Google は種類をまたいで zIndex で重ねる。
      zIndex: googleZIndex(OverlayKind.GroundImage, 0),
      // Taps pass through to the map; the core cascade resolves them.
      clickable: false,
    );
    _store.put(overlay);
    return overlay;
  }

  @override
  void removeGroundImage(
    GroundImageEntityInterface<GoogleMapActualGroundImage> entity,
  ) {
    _store.remove(entity.groundImage.groundOverlayId);
  }

  @override
  GoogleMapActualGroundImage? updateGroundImageProperties(
    GoogleMapActualGroundImage groundImage,
    GroundImageEntityInterface<GoogleMapActualGroundImage> current,
    GroundImageEntityInterface<GoogleMapActualGroundImage> prev,
  ) {
    final finger = current.fingerPrint;
    final prevFinger = prev.fingerPrint;
    if (finger.bounds != prevFinger.bounds ||
        finger.image != prevFinger.image) {
      final replacement = createGroundImage(current.state);
      if (replacement == null) return groundImage;
      _store.remove(groundImage.groundOverlayId);
      return replacement;
    }
    final next = groundImage.copyWith(
      transparencyParam: _transparency(current.state),
    );
    _store.put(next);
    return next;
  }

  @override
  Future<void> onPostProcess() => _store.flush();
}
