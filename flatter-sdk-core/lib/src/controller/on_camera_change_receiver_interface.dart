import 'dart:async';

import '../map/map_camera_position_base.dart';

abstract interface class OnCameraChangeReceiverInterface {
  FutureOr<void> onCameraChanged(MapCameraPosition mapCameraPosition);
}
