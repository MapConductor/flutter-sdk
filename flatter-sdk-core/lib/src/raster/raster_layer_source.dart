import '../map/attribution_rule.dart';
import '../overlay_value_hash.dart';

enum TileScheme { XYZ, TMS }

sealed class RasterLayerSource {
  const RasterLayerSource();
  static const DEFAULT_TILE_SIZE = 512;

  const factory RasterLayerSource.UrlTemplate({
    required String template,
    int tileSize,
    int? minZoom,
    int? maxZoom,
    List<AttributionRule> attributionRules,
    TileScheme scheme,
  }) = UrlTemplate;

  const factory RasterLayerSource.TileJson({required String url}) = TileJson;
  const factory RasterLayerSource.ArcGisService({required String serviceUrl}) =
      ArcGisService;
}

class UrlTemplate extends RasterLayerSource {
  const UrlTemplate({
    required this.template,
    this.tileSize = RasterLayerSource.DEFAULT_TILE_SIZE,
    this.minZoom,
    this.maxZoom,
    this.attributionRules = const [],
    this.scheme = TileScheme.XYZ,
  });

  final String template;
  final int tileSize;
  final int? minZoom;
  final int? maxZoom;
  final List<AttributionRule> attributionRules;
  final TileScheme scheme;

  @override
  bool operator ==(Object other) =>
      other is UrlTemplate &&
      template == other.template &&
      tileSize == other.tileSize &&
      minZoom == other.minZoom &&
      maxZoom == other.maxZoom &&
      overlayListEquals(attributionRules, other.attributionRules) &&
      scheme == other.scheme;

  @override
  int get hashCode => combineOverlayHashes([
        overlayValueHash(template),
        tileSize,
        minZoom ?? 0,
        maxZoom ?? 0,
        overlayListHash(attributionRules, seed: 1),
        scheme.hashCode,
      ]);
}

class TileJson extends RasterLayerSource {
  const TileJson({required this.url});
  final String url;
  @override
  bool operator ==(Object other) => other is TileJson && url == other.url;
  @override
  int get hashCode => overlayValueHash(url);
}

class ArcGisService extends RasterLayerSource {
  const ArcGisService({required this.serviceUrl});
  final String serviceUrl;
  @override
  bool operator ==(Object other) =>
      other is ArcGisService && serviceUrl == other.serviceUrl;
  @override
  int get hashCode => overlayValueHash(serviceUrl);
}
