import 'marker.dart';
import 'marker_animation.dart';

class MarkerAnimationOverlayEntry {
  const MarkerAnimationOverlayEntry(
      {required this.id,
      required this.state,
      required this.icon,
      required this.animation,
      required this.durationMillis,
      required this.onFinished});
  final String id;
  final MarkerState state;
  final BitmapIcon icon;
  final MarkerAnimation animation;
  final int durationMillis;
  final void Function() onFinished;
}

abstract interface class MarkerAnimationOverlayHost {
  void start(MarkerAnimationOverlayEntry entry);
  void cancel(String id);
}
