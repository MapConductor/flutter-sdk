import 'dart:ui' show Offset, Size;

/// The top-left corner of an info bubble on screen, so that its tail touches
/// the point of the icon it belongs to.
///
/// [position] is the marker's point on screen. [iconSize] is the icon as
/// drawn; [Size.zero] for a bubble at a bare position. [iconAnchor] is where
/// on the icon the map point is (0..1); with (0.5, 0.5) the icon's centre is
/// on [position]. [infoAnchor] is where on the icon the bubble attaches
/// (0..1). [tailOffset] is where on the bubble that point is (0..1); (0.5, 1)
/// is the middle of its bottom edge. [bubbleSize] is the bubble as measured;
/// before it is measured the result is not where the bubble will be, so do
/// not show it yet.
///
/// The same arithmetic as android-sdk-core / js-sdk-core / ios-sdk-core; the
/// shared cases are MapConductor/parity `vectors/info-bubble.json`.
Offset infoBubbleOffset({
  required Offset position,
  required Size iconSize,
  required Offset iconAnchor,
  required Offset infoAnchor,
  required Offset tailOffset,
  required Size bubbleSize,
}) {
  double axis(double point, double tail, double bubble, double anchor,
          double info, double icon) =>
      point +
      (-tail * bubble) + // tail 0.5: the bubble's middle on the point
      ((0.5 - anchor) * icon) + // anchor 0.5: the icon's middle on the map point
      ((info - 0.5) * icon); // info 0.5: the bubble at the icon's middle
  return Offset(
    axis(position.dx, tailOffset.dx, bubbleSize.width, iconAnchor.dx,
        infoAnchor.dx, iconSize.width),
    axis(position.dy, tailOffset.dy, bubbleSize.height, iconAnchor.dy,
        infoAnchor.dy, iconSize.height),
  );
}
