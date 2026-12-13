import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import '../maplibre_map_view_holder.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import '../maplibre_shape_overlay_renderer.dart' show MapLibreActualGroundImage;
import 'maplibre_ground_image_handle.dart';
import '../maplibre_overlay_stacking.dart';

class MapLibreGroundImageOverlayRenderer
    extends AbstractGroundImageOverlayRenderer<MapLibreActualGroundImage> {
  MapLibreGroundImageOverlayRenderer({required this.holder});
  final MapLibreMapViewHolderInterface holder;
  ml.MapLibreMapController get map => holder.map;
  final _images = <String, GroundImageState>{};
  final _mounted = <String, MapLibreGroundImageHandle>{};
  final _dirty = <String>{};

  void resetStyle() {
    _mounted.clear();
    _dirty.addAll(_images.keys);
  }

  @override
  MapLibreActualGroundImage? updateGroundImageProperties(
    MapLibreActualGroundImage groundImage,
    GroundImageEntityInterface<MapLibreActualGroundImage> current,
    GroundImageEntityInterface<MapLibreActualGroundImage> prev,
  ) => createGroundImage(current.state);
  @override
  MapLibreActualGroundImage? createGroundImage(GroundImageState state) {
    _images[state.id] = state;
    _dirty.add(state.id);
    return state.id;
  }

  @override
  void removeGroundImage(
    GroundImageEntityInterface<MapLibreActualGroundImage> entity,
  ) {
    _images.remove(entity.state.id);
    _dirty.add(entity.state.id);
  }

  @override
  Future<void> onPostProcess() async {
    for (final id in _dirty.toList()) {
      final state = _images[id];
      final previous = _mounted[id];
      final next = state == null ? null : MapLibreGroundImageHandle(state);
      if (previous != null) {
        if (previous.applied == next?.applied) {
          _dirty.remove(id);
          continue;
        }
        await MapLibreOverlayStacking.remove(map, previous.layerId);
        await map.removeSource(previous.sourceId);
        _mounted.remove(id);
      }
      final sw = state?.bounds.southWest;
      final ne = state?.bounds.northEast;
      if (next != null &&
          state != null &&
          state.image.isNotEmpty &&
          sw != null &&
          ne != null) {
        await map.addImageSource(
          next.sourceId,
          state.image,
          ml.LatLngQuad(
            topLeft: ml.LatLng(ne.latitude, sw.longitude),
            topRight: ml.LatLng(ne.latitude, ne.longitude),
            bottomRight: ml.LatLng(sw.latitude, ne.longitude),
            bottomLeft: ml.LatLng(sw.latitude, sw.longitude),
          ),
        );
        await MapLibreOverlayStacking.add(
          map,
          MapLibreLayer(
            id: next.layerId,
            sourceId: next.sourceId,
            properties: ml.RasterLayerProperties(
              rasterOpacity: state.opacity.clamp(0.0, 1.0),
            ),
          ),
          MapLibreOverlayStacking.key(OverlayKind.GroundImage),
        );
        _mounted[id] = next;
      }
      _dirty.remove(id);
    }
  }
}
