import 'marker.dart';

/// Copies [source]'s values into [target], the marker already on the map with
/// the same id (see `OwnedOverlays`). android-sdk-core, js-sdk-core and
/// ios-sdk-core have the same function. Equal values are left alone by the
/// fields themselves.
void syncMarkerState(MarkerState target, MarkerState source) {
  target.position = source.position;
  target.extra = source.extra;
  target.icon = source.icon;
  target.animate(source.getAnimation());
  target.clickable = source.clickable;
  target.draggable = source.draggable;
  target.zIndex = source.zIndex;
  target.onClick = source.onClick;
  target.onDragStart = source.onDragStart;
  target.onDrag = source.onDrag;
  target.onDragEnd = source.onDragEnd;
  target.onAnimateStart = source.onAnimateStart;
  target.onAnimateEnd = source.onAnimateEnd;
  target.onAdded = source.onAdded;
}
