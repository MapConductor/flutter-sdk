import 'circle.dart';

/// Copies [source]'s values into [target], the circle already on the map with
/// the same id (see `OwnedOverlays`). android-sdk-core, js-sdk-core and
/// ios-sdk-core have the same function. Equal values are left alone by the
/// fields themselves.
void syncCircleState(CircleState target, CircleState source) {
  target.center = source.center;
  target.radiusMeters = source.radiusMeters;
  target.strokeColor = source.strokeColor;
  target.strokeWidth = source.strokeWidth;
  target.fillColor = source.fillColor;
  target.geodesic = source.geodesic;
  target.clickable = source.clickable;
  target.zIndex = source.zIndex;
  target.extra = source.extra;
  target.onClick = source.onClick;
  target.onAdded = source.onAdded;
}
