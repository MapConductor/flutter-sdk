import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'google_map_view_controller.dart';

/// android-sdk の `GoogleMapViewControllerStore`。
class GoogleMapViewControllerStore
    extends StaticHolder<GoogleMapViewController> {
  GoogleMapViewControllerStore._();
  static final instance = GoogleMapViewControllerStore._();
}
