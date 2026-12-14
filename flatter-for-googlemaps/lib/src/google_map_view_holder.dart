import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'geo_point.dart';
import 'geo_rect_bounds.dart';
import 'google_map_platform_map.dart';

export 'geo_point.dart';
export 'google_map_platform_map.dart';

/// android-sdk の `GoogleMapViewHolder`。
///
/// Android projects synchronously through `GoogleMap.projection`. The plugin
/// projects over a platform channel, so the synchronous [toScreenOffset]
/// answers from the positions projected for the current tap
/// ([withTapProjection]) and [toScreenOffsetAsync] asks the map; both are
/// logical pixels (dp).
class GoogleMapViewHolder
    extends MapViewHolderInterface<GoogleMapPlatformMap, GoogleMapPlatformMap> {
  GoogleMapViewHolder(this.map);

  @override
  final GoogleMapPlatformMap map;
  @override
  GoogleMapPlatformMap get mapView => map;

  /// The map's size in logical pixels, from the widget's layout.
  Size? size;
  final _projected = <(double, double), Offset>{};

  @override
  Size? viewportSizePx() => size;

  /// The screen position of [position] in logical pixels.
  Future<Offset> toScreenOffsetAsync(GeoPointInterface position) =>
      map.toScreenLocation(position.toLatLng());

  @override
  Offset? toScreenOffset(GeoPointInterface position) =>
      _projected[(position.latitude, position.longitude)];

  @override
  Future<GeoPoint?> fromScreenOffset(Offset offset) async =>
      (await map.fromScreenLocation(offset)).toGeoPoint();

  /// Provides screen coordinates for the synchronous core tap cascade:
  /// [markers] are projected first, then [dispatch] runs with
  /// [toScreenOffset] answering for them.
  Future<void> withTapProjection(
    GeoPointInterface position,
    math.Point<double> pixel,
    Iterable<GeoPointInterface> markers,
    void Function() dispatch,
  ) async {
    final points = {
      for (final point in markers) (point.latitude, point.longitude),
    }.toList();
    final projected = await Future.wait([
      for (final point in points)
        map.toScreenLocation(
          googleLatLng(GeoPoint.fromLatLong(point.$1, point.$2)),
        ),
    ]);
    _projected[(position.latitude, position.longitude)] = Offset(
      pixel.x,
      pixel.y,
    );
    try {
      for (var i = 0; i < points.length; i++) {
        _projected.putIfAbsent(points[i], () => projected[i]);
      }
      dispatch();
    } finally {
      _projected.clear();
    }
  }

  Future<GeoRectBounds> boundsOfScreenRect(
    double left,
    double top,
    double right,
    double bottom,
  ) async {
    final corners = await _corners(left, top, right, bottom);
    final bounds = GeoRectBounds();
    corners.forEach(bounds.extend);
    return bounds;
  }

  Future<List<GeoPoint>> _corners(
    double left,
    double top,
    double right,
    double bottom,
  ) async => [
    for (final corner in await Future.wait([
      map.fromScreenLocation(Offset(left, bottom)),
      map.fromScreenLocation(Offset(right, bottom)),
      map.fromScreenLocation(Offset(left, top)),
      map.fromScreenLocation(Offset(right, top)),
    ]))
      corner.toGeoPoint(),
  ];

  /// Android's `projection.visibleRegion`.
  Future<VisibleRegion> visibleRegion() async {
    final rect = (await map.getVisibleRegion()).toGeoRectBounds();
    final view = size;
    if (view == null || view.width <= 0 || view.height <= 0) {
      return VisibleRegion(bounds: rect);
    }
    final corners = await _corners(0, 0, view.width, view.height);
    return VisibleRegion(
      bounds: rect,
      nearLeft: corners[0],
      nearRight: corners[1],
      farLeft: corners[2],
      farRight: corners[3],
    );
  }
}
