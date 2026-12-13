import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import 'maplibre_map_view_holder.dart';
import 'maplibre_overlay_stacking.dart';

part 'circle/maplibre_circle_overlay_renderer.dart';
part 'circle/maplibre_circle_layer.dart';
part 'circle/maplibre_circle_controller.dart';
part 'polygon/maplibre_polygon_overlay_renderer.dart';
part 'polygon/maplibre_polygon_layer.dart';
part 'polygon/maplibre_polygon_controller.dart';
part 'polyline/maplibre_polyline_overlay_renderer.dart';
part 'polyline/maplibre_polyline_layer.dart';
part 'polyline/maplibre_polyline_controller.dart';
part 'polygon/maplibre_polygon_composite_renderer.dart';

part 'maplibre_type_alias.dart';
part 'maplibre_poly_utils.dart';

/// Writes [features] into the GeoJSON source [sourceId]. The source is not
/// there while a style is loading; the next style load draws again.
Future<void> _setGeoJson(
  ml.MapLibreMapController map,
  String sourceId,
  Iterable<MapLibreFeature> features,
) async {
  try {
    await map.setGeoJsonSource(sourceId, mapLibreFeatures(features));
  } catch (_) {}
}
