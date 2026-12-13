import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'maplibre_design.dart';

import 'maplibre_view_controller.dart' show MapLibreDesignTypeChangeHandler;
export 'maplibre_view_controller.dart' show MapLibreDesignTypeChangeHandler;

abstract interface class MapLibreViewControllerInterface
    implements
        MapViewControllerInterface,
        MarkerCapableInterface,
        PolylineCapableInterface,
        PolygonCapableInterface,
        CircleCapableInterface,
        GroundImageCapableInterface,
        RasterLayerCapableInterface {
  void setMapDesignType(MapLibreMapDesignTypeInterface value);
  void setMapDesignTypeChangeListener(MapLibreDesignTypeChangeHandler listener);
}
