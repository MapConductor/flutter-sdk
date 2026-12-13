import '../features/geo_rect_bounds.dart';

class CameraRestriction {
  const CameraRestriction({this.bounds, this.minZoom, this.maxZoom});

  static const None = CameraRestriction();

  final GeoRectBounds? bounds;
  final double? minZoom;
  final double? maxZoom;

  bool get isEmpty =>
      (bounds?.isEmpty ?? true) && minZoom == null && maxZoom == null;
}
