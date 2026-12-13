import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import 'geo_point.dart';
import 'geo_rect_bounds.dart';
export 'geo_point.dart';

abstract class MapLibreMapViewHolderInterface
    extends
        MapViewHolderInterface<
          ml.MapLibreMapController,
          ml.MapLibreMapController
        > {
  /// Whether the current style is loaded and the overlay sources are on it:
  /// what android-sdk reads as `holder.map.style != null`.
  bool get styleLoaded;

  Future<Offset> toScreenOffsetAsync(GeoPointInterface position) async {
    final pixel = await map.toScreenLocation(mapLibreLatLng(position));
    return Offset(pixel.x.toDouble(), pixel.y.toDouble());
  }
}

class MapLibreMapViewHolder extends MapLibreMapViewHolderInterface {
  MapLibreMapViewHolder(this.map);

  @override
  final ml.MapLibreMapController map;
  @override
  ml.MapLibreMapController get mapView => map;
  @override
  bool styleLoaded = false;
  Size? size;
  final _projected = <(double, double), Offset>{};

  @override
  Size? viewportSizePx() => size;

  /// Provides native screen coordinates for the synchronous core tap cascade.
  Future<void> withTapProjection(
    GeoPointInterface position,
    math.Point<double> pixel,
    Iterable<GeoPointInterface> markers,
    void Function() dispatch,
  ) async {
    final points = {
      for (final point in markers) (point.latitude, point.longitude),
    }.toList();
    final projected = points.isEmpty
        ? <math.Point>[]
        : await map.toScreenLocationBatch(
            points.map((point) => ml.LatLng(point.$1, point.$2)),
          );
    _projected[(position.latitude, position.longitude)] = Offset(pixel.x, pixel.y);
    try {
      for (var i = 0; i < points.length; i++) {
        _projected.putIfAbsent(
          points[i],
          () => Offset(projected[i].x.toDouble(), projected[i].y.toDouble()),
        );
      }
      dispatch();
    } finally {
      _projected.clear();
    }
  }

  @override
  Offset? toScreenOffset(GeoPointInterface position) =>
      _projected[(position.latitude, position.longitude)];


  @override
  Future<GeoPoint> fromScreenOffset(Offset offset) async =>
      mapConductorPoint(await map.toLatLng(math.Point(offset.dx, offset.dy)));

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
  ) => Future.wait([
    fromScreenOffset(Offset(left, bottom)),
    fromScreenOffset(Offset(right, bottom)),
    fromScreenOffset(Offset(left, top)),
    fromScreenOffset(Offset(right, top)),
  ]);

  Future<VisibleRegion> visibleRegion() async {
    final bounds = await map.getVisibleRegion();
    final rect = bounds.toGeoRectBounds();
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
