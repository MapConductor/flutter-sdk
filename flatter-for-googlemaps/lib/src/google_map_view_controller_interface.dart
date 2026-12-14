import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'google_map_design.dart';

/// android-sdk の `GoogleMapDesignTypeChangeHandler`。
typedef GoogleMapDesignTypeChangeHandler =
    void Function(GoogleMapDesignType value);

abstract interface class GoogleMapViewControllerInterface
    implements
        MapViewControllerInterface,
        GroundImageCapableInterface,
        PolygonCapableInterface,
        MarkerCapableInterface,
        PolylineCapableInterface,
        CircleCapableInterface,
        RasterLayerCapableInterface {
  void setMapDesignType(GoogleMapDesignType value);
  void setMapDesignTypeChangeListener(
    GoogleMapDesignTypeChangeHandler listener,
  );
}
