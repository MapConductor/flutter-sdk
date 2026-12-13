import 'dart:async';

import '../map/camera_bearing.dart';
import '../map/map_camera_position_base.dart';
import 'marker_draw_order.dart';

class MarkerDrawOrderTracker {
  MarkerDrawOrderTracker({
    this.settle = const Duration(milliseconds: 150),
    required this.onChanged,
  });

  final Duration settle;
  final FutureOr<void> Function(MarkerDrawOrderFrame) onChanged;
  MarkerDrawOrderFrame _frame = MarkerDrawOrderFrame.NorthUp;
  MarkerDrawOrderFrame _target = MarkerDrawOrderFrame.NorthUp;
  Timer? _pending;

  MarkerDrawOrderFrame get frame => _frame;

  void onCameraChanged(MapCameraPosition camera) {
    final next = MarkerDrawOrderFrame(
        headingDegrees: CameraBearing.toNativeHeading(camera.bearing),
        originLongitude: camera.position.longitude);
    if (!next.differsEnoughFrom(_target)) return;
    _target = next;
    _pending?.cancel();
    _pending = Timer(settle, () {
      _pending = null;
      _frame = next;
      unawaited(Future<void>.sync(() => onChanged(next)));
    });
  }

  void dispose() {
    _pending?.cancel();
    _pending = null;
  }
}

abstract interface class MarkerDrawOrderReceiver {
  FutureOr<void> onDrawOrderFrameChanged(MarkerDrawOrderFrame frame);
}
