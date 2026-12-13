part of 'default_marker_icon.dart';

/// Adapter for pre-rendered, possibly non-square icons.
class BitmapMarkerIcon implements MarkerIconWithExtent {
  BitmapMarkerIcon(this.bitmap, {this.infoAnchor = _top});
  final BitmapIcon bitmap;
  @override
  final Offset infoAnchor;
  @override
  Offset get anchor => bitmap.anchor;
  @override
  double get scale => 1;
  @override
  double get iconSize => bitmap.size.height;
  @override
  bool get debug => false;
  @override
  Size get extentRatio =>
      Size(bitmap.size.width / iconSize, 1);
  @override
  BitmapIcon toBitmapIcon() => bitmap;
}
