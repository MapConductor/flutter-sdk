import 'dart:ui' show Offset;

import '../features/geo_point.dart';
import '../marker/marker_icon.dart';
import 'info_bubble_stacking.dart' show sortInfoBubblesForStacking;

/// A bubble on a map: what it is attached to and what it shows.
///
/// [content] is the UI layer's own handle for the bubble's content (the
/// Flutter widget layer keeps a widget builder here); core never looks inside
/// it. android-sdk-core's and js-sdk-core's `InfoBubbleEntry` have the same
/// fields (MapConductor/parity manifest).
class InfoBubbleEntry {
  const InfoBubbleEntry({
    required this.id,
    required this.positionProvider,
    this.zIndexProvider,
    this.icon,
    this.tailOffset = const Offset(0.5, 1.0),
    required this.content,
  });

  final String id;

  /// Read whenever the bubble is placed, so it follows a moving marker.
  final GeoPointInterface Function() positionProvider;

  /// The zIndex of the marker the bubble belongs to, read when the bubbles are
  /// stacked (see [sortInfoBubblesForStacking]). Null for a bubble at a
  /// position.
  final int? Function()? zIndexProvider;
  final MarkerIconInterface? icon;
  final Offset tailOffset;
  final Object content;
}

/// What shows a map's bubbles on screen: the widget layer's `InfoBubbleLayer`,
/// which needs the map's projection. The map view makes it and hands it to
/// `MapViewBinder.bindOverlays`; the binder tells it what to show and when a
/// marker moved. ios-sdk-core's `InfoBubbleHost` (MapConductor/parity
/// manifest); on android the Compose layer reads `MapViewScope.bubbleFlow`.
abstract interface class InfoBubbleHost {
  /// The bubbles to show now; any other goes.
  void syncInfoBubbles(List<InfoBubbleEntry> entries);

  /// The marker with this id moved: place its bubble again.
  void updateInfoBubblePosition(String id);

  /// Place every bubble again (the camera or the markers moved).
  void updateAllLayouts();

  /// Take every bubble off the screen.
  void unbind();
}
