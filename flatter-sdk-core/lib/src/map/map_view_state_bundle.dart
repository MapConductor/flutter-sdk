import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import '../internal_map_conductor_api.dart';
import 'attribution_rule.dart';
import 'map_camera_position_base.dart';
import 'map_paddings_impl.dart';
import 'map_ui_settings.dart';

typedef Bundle = Map<String, Object?>;

/// JSON-compatible equivalent of Android's Bundle. List inputs are accepted
/// when migrating the earlier flat Flutter restoration format.
@InternalMapConductorApi()
abstract final class MapViewStateBundle {
  static const KEY_ATTRIBUTION_RULES = 'attributionRules';
  static const KEY_UI_SETTINGS = 'uiSettings';
  static double _number(Object? value) => (value as num?)?.toDouble() ?? 0;
  static void putAttributionRules(Bundle bundle, List<AttributionRule> rules,
      {String key = KEY_ATTRIBUTION_RULES}) {
    bundle[key] = attributionRulesToBundle(rules);
  }

  static List<AttributionRule> getAttributionRules(Bundle? bundle,
          {String key = KEY_ATTRIBUTION_RULES}) =>
      _readAttributionRules(bundle?[key]);
  static Bundle attributionRulesToBundle(List<AttributionRule> rules) => {
        'count': rules.length,
        for (final (i, rule) in rules.indexed)
          '$i': _attributionRuleToBundle(rule)
      };
  static List<AttributionRule> attributionRulesFromBundle(Bundle? bundle) =>
      _readAttributionRules(bundle);
  static List<AttributionRule> _readAttributionRules(Object? bundle) {
    if (bundle == null) return [];
    if (bundle is List)
      return bundle
          .whereType<Bundle>()
          .map(_attributionRuleFromBundle)
          .whereType<AttributionRule>()
          .toList();
    final data = bundle as Bundle;
    final count = data['count'] as int? ?? 0;
    // Ignore gaps and unknown entries without iterating untrusted count values.
    final indices = data.keys
        .map(int.tryParse)
        .whereType<int>()
        .where((i) => i >= 0 && i < count && data.containsKey('$i'))
        .toSet()
        .toList()
      ..sort();
    return [
      for (final i in indices)
        if (data['$i'] case final Bundle rule) _attributionRuleFromBundle(rule)
    ].whereType<AttributionRule>().toList();
  }

  static Bundle _attributionRuleToBundle(AttributionRule rule) => {
        'attribution': rule.attribution,
        if (rule.minZoom != null) 'minZoom': rule.minZoom,
        if (rule.maxZoom != null) 'maxZoom': rule.maxZoom,
        if (rule.bounds != null) 'bounds': _boundsToBundle(rule.bounds!)
      };
  static AttributionRule? _attributionRuleFromBundle(Bundle? bundle) {
    final text = bundle?['attribution'] ?? bundle?['text'];
    if (bundle == null || text is! String) return null;
    return AttributionRule(
        attribution: text,
        minZoom: (bundle['minZoom'] ?? bundle['min']) as int?,
        maxZoom: (bundle['maxZoom'] ?? bundle['max']) as int?,
        bounds: _boundsFromBundle(bundle['bounds']));
  }

  static Bundle _boundsToBundle(GeoRectBounds bounds) => {
        if (bounds.southWest != null)
          'southWest': _pointToBundle(bounds.southWest!),
        if (bounds.northEast != null)
          'northEast': _pointToBundle(bounds.northEast!)
      };
  static GeoRectBounds? _boundsFromBundle(Object? value) {
    if (value == null) return null;
    if (value is List)
      return GeoRectBounds(
          southWest: _pointFromBundle(value[0]),
          northEast: _pointFromBundle(value[1]));
    final data = value as Bundle;
    return GeoRectBounds(
        southWest: _pointFromBundle(data['southWest']),
        northEast: _pointFromBundle(data['northEast']));
  }

  static Bundle _pointToBundle(GeoPointInterface point) => {
        'latitude': point.latitude,
        'longitude': point.longitude,
        'altitude': point.altitude ?? 0.0
      };
  static GeoPoint? _pointFromBundle(Object? value) {
    if (value == null) return null;
    if (value is List)
      return GeoPoint(
          latitude: _number(value[0]),
          longitude: _number(value[1]),
          altitude: _number(value[2]));
    final data = value as Bundle;
    return GeoPoint(
        latitude: _number(data['latitude']),
        longitude: _number(data['longitude']),
        altitude: _number(data['altitude']));
  }

  static Bundle paddingsToBundle(MapPaddingsInterface paddings) => {
        'top': paddings.top,
        'left': paddings.left,
        'bottom': paddings.bottom,
        'right': paddings.right
      };
  static MapPaddings? paddingsFromBundle(Bundle? bundle) =>
      _readPaddings(bundle);
  static MapPaddings? _readPaddings(Object? bundle) {
    if (bundle == null) return null;
    if (bundle is List) {
      double? side(int i) => (bundle[i] as num?)?.toDouble();
      return MapPaddings(
          left: side(0), top: side(1), right: side(2), bottom: side(3));
    }
    final p = bundle as Bundle;
    return MapPaddings(
        top: _number(p['top']),
        left: _number(p['left']),
        bottom: _number(p['bottom']),
        right: _number(p['right']));
  }

  static Bundle uiSettingsToBundle(MapUISettings settings) => {
        'scrollGesture': settings.scrollGesture,
        'zoomGesture': settings.zoomGesture,
        'rotateGesture': settings.rotateGesture,
        'tiltGesture': settings.tiltGesture,
        'paddings': paddingsToBundle(settings.paddings)
      };
  static MapUISettings? uiSettingsFromBundle(Bundle? bundle) {
    if (bundle == null) return null;
    return MapUISettings(
        scrollGesture:
            (bundle['scrollGesture'] ?? bundle['scroll'] ?? true) as bool,
        zoomGesture: bundle['zoomGesture'] as bool? ?? true,
        rotateGesture:
            (bundle['rotateGesture'] ?? bundle['rotate'] ?? true) as bool,
        tiltGesture: bundle['tiltGesture'] as bool? ?? true,
        paddings: _readPaddings(bundle['paddings'] ?? bundle['uiPadding']) ??
            MapPaddings.Zeros);
  }

  static Bundle cameraToBundle(MapCameraPositionInterface camera) => {
        'zoom': camera.zoom,
        'tilt': camera.tilt,
        'bearing': camera.bearing,
        ..._pointToBundle(camera.position),
        if (camera.paddings != null)
          'paddings': paddingsToBundle(camera.paddings!)
      };
  static MapCameraPosition cameraFromBundle(Bundle? bundle,
      {MapPaddingsInterface? fallbackPaddings}) {
    final data = bundle ?? const <String, Object?>{};
    final legacy = data.containsKey('position');
    double? field(String key) =>
        legacy ? (data[key] as num?)?.toDouble() : _number(data[key]);
    return MapCameraPosition(
        position: _pointFromBundle(legacy ? data['position'] : data) ??
            const GeoPoint(latitude: 0, longitude: 0),
        zoom: field('zoom'),
        bearing: field('bearing'),
        tilt: field('tilt'),
        fov: legacy ? field('fov') : null,
        paddings: _readPaddings(data[legacy ? 'padding' : 'paddings']) ??
            fallbackPaddings);
  }
}
