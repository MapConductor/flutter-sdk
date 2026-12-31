import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/widgets.dart';

import 'info_bubble.dart';

/// Bubbles in a map's `content`: android-sdk-compose's
/// `MapViewScope.InfoBubble(...)` / `InfoBubbleCustom(...)`
/// (`InfoBubbleCompose.kt`).
///
/// ```dart
/// content: (scope) => scope
///   ..marker(store)
///   ..infoBubble(marker: store, child: Text(store.extra as String)),
/// ```
///
/// A bubble is declared on every run of `content` it should show in; a run
/// that leaves it out takes it off. It follows its marker: a marker moved in
/// place moves its bubble too. The map view's `InfoBubbleLayer` places it
/// over the map.
extension InfoBubbleScope on MapViewScope {
  /// A bubble drawn by [InfoBubble], attached to [marker] (its tail at the
  /// icon's `infoAnchor`) or, without a marker, to [position] (its tail on
  /// the point). Give exactly one of the two. [id] tells bubbles at a
  /// position apart; a marker's bubble has the marker's id.
  void infoBubble({
    MarkerState? marker,
    GeoPoint? position,
    String? id,
    Color bubbleColor = const Color(0xffffffff),
    Color borderColor = const Color(0xff000000),
    double borderWidth = 2,
    double contentPadding = 8,
    double cornerRadius = 4,
    double tailSize = 8,
    VoidCallback? onTap,
    required Widget child,
  }) {
    if ((marker == null) == (position == null)) {
      throw ArgumentError('infoBubble needs a marker or a position, not both');
    }
    final drawn = InfoBubble(
      bubbleColor: bubbleColor,
      borderColor: borderColor,
      borderWidth: borderWidth,
      contentPadding: contentPadding,
      cornerRadius: cornerRadius,
      tailSize: tailSize,
      onTap: onTap,
      child: child,
    );
    if (marker != null) {
      _markerBubble(marker, const Offset(0.5, 1), drawn);
    } else {
      final at = position!;
      declareInfoBubble(InfoBubbleEntry(
        id: id ?? 'position:${at.latitude},${at.longitude}',
        positionProvider: () => at,
        content: drawn,
      ));
    }
  }

  /// A bubble that draws itself, tail included: [child] is shown as it is,
  /// with the point of [tailOffset] (0..1 of its size; (1, 0.5) is the middle
  /// of its right edge) on [marker]'s icon at its `infoAnchor`.
  void infoBubbleCustom({
    required MarkerState marker,
    required Offset tailOffset,
    required Widget child,
  }) =>
      _markerBubble(marker, tailOffset, child);

  void _markerBubble(MarkerState marker, Offset tailOffset, Widget content) =>
      declareInfoBubble(InfoBubbleEntry(
        id: marker.id,
        positionProvider: () => marker.position,
        // Stacked as its marker: read when the bubbles are stacked.
        zIndexProvider: () => marker.zIndex,
        // The marker draws the default pin without an icon; the bubble is
        // placed on the same pin.
        icon: marker.icon ?? DefaultMarkerIcon(),
        tailOffset: tailOffset,
        content: content,
      ));
}
