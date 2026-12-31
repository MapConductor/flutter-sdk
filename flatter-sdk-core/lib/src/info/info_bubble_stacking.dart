import '../marker/marker_draw_order.dart';
import 'info_bubble_entry.dart';

/// The bubbles back to front: each stacked as the marker it belongs to, so the
/// bubble of the marker in front is in front (a bubble at a position as a
/// marker with no zIndex there). [headingDegrees] and [originLongitude] are
/// the camera's, as for [MarkerDrawOrder.of]. The UI layer draws them in this
/// order. js-sdk-core's `sortInfoBubblesForStacking`.
List<B> sortInfoBubblesForStacking<B extends InfoBubbleEntry>(
  Iterable<B> bubbles, {
  double headingDegrees = 0,
  double originLongitude = 0,
}) =>
    sortByMarkerDrawOrder(
      bubbles,
      (bubble) => bubble.zIndexProvider?.call(),
      (bubble) => bubble.positionProvider(),
      headingDegrees: headingDegrees,
      originLongitude: originLongitude,
    );
