import 'package:flatter_sdk_core/flatter_sdk_core.dart';

abstract class MapLibreMapDesignTypeInterface
    extends MapDesignTypeInterface<String> {
  String get styleJsonURL;
}

class MapLibreDesign extends MapLibreMapDesignTypeInterface {
  MapLibreDesign({
    required this.id,
    required this.styleJsonURL,
    this.attributionRules = const [],
  });

  static final DemoTiles = MapLibreDesign(
    id: 'demo',
    styleJsonURL: 'https://demotiles.maplibre.org/style.json',
  );
  static final MapTilerTonerJa = _osm('maptiler-toner-ja');
  static final MapTilerTonerEn = _osm('maptiler-toner-en');
  static final OsmBright = _osm('osm-bright');
  static final OsmBrightEn = _osm('osm-bright-en');
  static final OsmBrightJa = _osm('osm-bright-ja');
  static final MapTilerBasicEn = _osm('maptiler-basic-en');
  static final OpenMapTiles = _osm('openmaptiles');
  static final MapTilerBasicJa = _osm('maptiler-basic-ja');

  static MapLibreDesign _osm(String id) => MapLibreDesign(
    id: id,
    styleJsonURL: 'https://tile.openstreetmap.jp/styles/$id/style.json',
  );

  @override
  final String id;
  @override
  final String styleJsonURL;
  @override
  final List<AttributionRule> attributionRules;

  @override
  String getValue() => 'mapDesign_id=$id,style=$styleJsonURL';
}
