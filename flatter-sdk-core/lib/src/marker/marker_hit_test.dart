import 'dart:ui' show Offset;
import 'marker.dart';
import 'marker_icon.dart';
import 'marker_icon_extent.dart';

abstract final class MarkerHitTest {
  static bool hitsIcon({
    required Offset touchScreen,
    required Offset markerScreen,
    required MarkerState state,
    MarkerIconInterface? defaultIcon,
    double density = 1,
  }) {
    // Screen offsets from a Flutter MapViewHolder are logical pixels, which
    // are already dp. android-sdk multiplies by the display density because
    // its offsets are physical pixels; the same multiplication here would
    // make the touch target devicePixelRatio times too large.
    final scale = density;
    final icon = state.icon ?? defaultIcon;
    final size = (icon?.iconSize ?? 48) * (icon?.scale ?? 1) * scale;
    final extent =
        icon == null ? MarkerIconExtent.square : MarkerIconExtent.ratio(icon);
    return hitsIconRect(
      dx: touchScreen.dx - markerScreen.dx,
      dy: touchScreen.dy - markerScreen.dy,
      iconWidthPx: size * extent.width,
      iconHeightPx: size * extent.height,
      anchorX: icon?.anchor.dx ?? 0.5,
      anchorY: icon?.anchor.dy ?? 1,
      tolerancePx: 14 * scale,
    );
  }

  static bool hitsIconRect({
    required double dx,
    required double dy,
    required double iconWidthPx,
    required double iconHeightPx,
    required double anchorX,
    required double anchorY,
    required double tolerancePx,
  }) {
    final left = -anchorX * iconWidthPx - tolerancePx;
    final right = (1 - anchorX) * iconWidthPx + tolerancePx;
    final top = -anchorY * iconHeightPx - tolerancePx;
    final bottom = (1 - anchorY) * iconHeightPx + tolerancePx;
    return left <= dx && dx <= right && top <= dy && dy <= bottom;
  }
}
