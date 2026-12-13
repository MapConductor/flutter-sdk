import 'marker.dart';
import 'marker_viewport_policy.dart';

class MarkerTilingOptions {
  const MarkerTilingOptions({
    this.enabled = true,
    this.debugTileOverlay = false,
    this.minMarkerCount = 2000,
    this.cacheSize = 8 * 1024 * 1024,
    this.iconScaleCallback,
    this.declutterPx = 0,
  });

  static const Default = MarkerTilingOptions();
  static const Disabled = MarkerTilingOptions(enabled: false);

  final bool enabled;
  final bool debugTileOverlay;
  final int minMarkerCount;
  final int cacheSize;
  final double Function(MarkerState, int)? iconScaleCallback;
  final int declutterPx;

  MarkerViewportPolicy get viewport => MarkerViewportPolicy.Disabled;

  bool shouldUseTiles(int markerCount) =>
      enabled && markerCount >= minMarkerCount;
}
