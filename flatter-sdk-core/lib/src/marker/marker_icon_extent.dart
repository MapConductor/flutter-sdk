import 'dart:ui' show Size;
import 'marker_icon.dart';

/// Icons with labels or other non-square geometry expose their rendered extent.
abstract interface class MarkerIconWithExtent implements MarkerIconInterface {
  Size get extentRatio;
}

abstract final class MarkerIconExtent {
  static const square = Size(1, 1);

  static Size ratio(MarkerIconInterface icon) =>
      icon is MarkerIconWithExtent ? icon.extentRatio : square;
}
