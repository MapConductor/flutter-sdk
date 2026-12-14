import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

/// android-sdk の `GoogleMap.MAP_TYPE_*`。値も Android SDK と同じ。
const MAP_TYPE_NONE = 0;
const MAP_TYPE_NORMAL = 1;
const MAP_TYPE_SATELLITE = 2;
const MAP_TYPE_TERRAIN = 3;
const MAP_TYPE_HYBRID = 4;

typedef GoogleMapDesignType = MapDesignTypeInterface<int>;

/// android-sdk の `sealed class GoogleMapDesign`。
class GoogleMapDesign extends GoogleMapDesignType {
  GoogleMapDesign._(this.id) : attributionRules = const [];

  /// android-sdk の `GoogleMapDesign.Custom`。
  GoogleMapDesign.Custom(this.id, {this.attributionRules = const []});

  static final Normal = GoogleMapDesign._(MAP_TYPE_NORMAL);
  static final Satellite = GoogleMapDesign._(MAP_TYPE_SATELLITE);
  static final Hybrid = GoogleMapDesign._(MAP_TYPE_HYBRID);
  static final Terrain = GoogleMapDesign._(MAP_TYPE_TERRAIN);
  static final None = GoogleMapDesign._(MAP_TYPE_NONE);

  @override
  final int id;
  @override
  final List<AttributionRule> attributionRules;

  @override
  int getValue() => id;

  static GoogleMapDesign Create(int id) => switch (id) {
    MAP_TYPE_NORMAL => Normal,
    MAP_TYPE_SATELLITE => Satellite,
    MAP_TYPE_HYBRID => Hybrid,
    MAP_TYPE_TERRAIN => Terrain,
    _ => None,
  };

  static GoogleMapDesignType toMapDesignType(int id) => Create(id);

  @override
  String toString() => 'GoogleMapDesign($id)';
}

/// The plugin's [gm.MapType] for a design's map type id (Android's
/// `GoogleMap.mapType` int). Unknown ids show no base map, as Android does.
gm.MapType googleMapType(GoogleMapDesignType design) =>
    switch (design.getValue()) {
      MAP_TYPE_NORMAL => gm.MapType.normal,
      MAP_TYPE_SATELLITE => gm.MapType.satellite,
      MAP_TYPE_TERRAIN => gm.MapType.terrain,
      MAP_TYPE_HYBRID => gm.MapType.hybrid,
      _ => gm.MapType.none,
    };
