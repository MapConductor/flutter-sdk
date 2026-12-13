import '../map/map_service_registry.dart';

abstract class RasterTilePreference {
  int get preferredTileSize;
  bool get layoutInDevicePixels => false;
}

final RasterTilePreferenceKey = MapServiceKey<RasterTilePreference>();
