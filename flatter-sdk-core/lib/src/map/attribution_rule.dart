import '../features/geo_rect_bounds.dart';
import '../raster/raster_layer.dart';
import '../raster/raster_layer_source.dart';
import 'map_camera_position_base.dart';

class AttributionRule {
  const AttributionRule(
      {required this.attribution, this.minZoom, this.maxZoom, this.bounds});

  final String attribution;
  final int? minZoom;
  final int? maxZoom;
  final GeoRectBounds? bounds;

  @override
  bool operator ==(Object other) =>
      other is AttributionRule &&
      attribution == other.attribution &&
      minZoom == other.minZoom &&
      maxZoom == other.maxZoom &&
      identical(bounds, other.bounds);

  @override
  int get hashCode => Object.hash(attribution, minZoom, maxZoom, bounds);
}

bool _inZoomRange(int zoom, int? minZoom, int? maxZoom) =>
    (minZoom == null || zoom >= minZoom) &&
    (maxZoom == null || zoom <= maxZoom);

List<String> resolveAttributionRules(
    List<AttributionRule> rules, MapCameraPositionInterface camera) {
  final zoom = camera.zoom.floor();
  final visibleBounds = camera.visibleRegion?.bounds;
  final result = <String>{};
  for (final rule in rules) {
    if (!_inZoomRange(zoom, rule.minZoom, rule.maxZoom)) continue;
    final bounds = rule.bounds;
    if (bounds != null &&
        !(visibleBounds == null
            ? bounds.contains(camera.position)
            : bounds.intersects(visibleBounds))) continue;
    final text = rule.attribution.trim();
    if (text.isNotEmpty) result.add(text);
  }
  return result.toList();
}

List<String> resolveMapAttributions(
  List<AttributionRule> designRules,
  Iterable<RasterLayerState> rasterLayers,
  MapCameraPositionInterface camera,
) {
  final zoom = camera.zoom.floor();
  final rasterRules = <AttributionRule>[];
  for (final layer in rasterLayers) {
    final source = layer.source;
    if (layer.visible &&
        source is UrlTemplate &&
        _inZoomRange(zoom, source.minZoom, source.maxZoom)) {
      rasterRules.addAll(source.attributionRules);
    }
  }
  return {
    ...resolveAttributionRules(designRules, camera),
    ...resolveAttributionRules(rasterRules, camera),
  }.toList();
}
