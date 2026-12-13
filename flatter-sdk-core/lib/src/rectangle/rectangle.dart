import 'dart:ui' show Color;

import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import '../overlay_value_hash.dart';
import '../polygon/polygon.dart';

// A private tear-off distinguishes an omitted handler from explicit null.
void _omittedHandler(Object _) {}

typedef OnRectangleEventHandler = void Function(RectangleEvent);
typedef OnRectangleAddedHandler = void Function(RectangleState);

enum _CopyArgument { omitted }

class RectangleState {
  RectangleState({
    required GeoRectBounds bounds,
    String? id,
    Color strokeColor = const Color(0xff000000),
    double strokeWidth = 1,
    Color fillColor = const Color(0x00000000),
    bool clickable = true,
    int zIndex = 0,
    Object? extra,
    this.onClick,
    this.onAdded,
  })  : _bounds = _copyBounds(bounds),
        id = id ??
            combineOverlayHashes([
              combineOverlayHashes([
                overlayValueHash(bounds.southWest),
                overlayValueHash(bounds.northEast),
              ]),
              signedInt32(strokeColor.toARGB32()),
              overlayFloatHash(strokeWidth),
              signedInt32(fillColor.toARGB32()),
              overlayValueHash(clickable),
              overlayValueHash(extra),
            ]).toString() {
    polygon = PolygonState(
      id: 'rectangle:${this.id}',
      points: _corners(bounds),
      strokeColor: strokeColor,
      strokeWidth: strokeWidth,
      fillColor: fillColor,
      clickable: clickable,
      zIndex: zIndex,
      extra: extra,
      onClick: (event) => this
          .onClick
          ?.call(RectangleEvent(state: this, clicked: event.clicked)),
      onAdded: (_) => this.onAdded?.call(this),
    );
  }

  final String id;
  late final PolygonState polygon;
  GeoRectBounds _bounds;
  OnRectangleEventHandler? onClick;
  OnRectangleAddedHandler? onAdded;

  GeoRectBounds get bounds => _copyBounds(_bounds);
  set bounds(GeoRectBounds value) {
    _bounds = _copyBounds(value);
    polygon.points = _corners(value);
  }

  Color get strokeColor => polygon.strokeColor;
  set strokeColor(Color value) => polygon.strokeColor = value;
  double get strokeWidth => polygon.strokeWidth;
  set strokeWidth(double value) => polygon.strokeWidth = value;
  Color get fillColor => polygon.fillColor;
  set fillColor(Color value) => polygon.fillColor = value;
  bool get clickable => polygon.clickable;
  set clickable(bool value) => polygon.clickable = value;
  int get zIndex => polygon.zIndex;
  set zIndex(int value) => polygon.zIndex = value;
  Object? get extra => polygon.extra;
  set extra(Object? value) => polygon.extra = value;

  RectangleState copy({
    GeoRectBounds? bounds,
    String? id,
    Color? strokeColor,
    double? strokeWidth,
    Color? fillColor,
    bool? clickable,
    int? zIndex,
    Object? extra = _CopyArgument.omitted,
    OnRectangleEventHandler? onClick = _omittedHandler,
    OnRectangleAddedHandler? onAdded = _omittedHandler,
  }) =>
      RectangleState(
        bounds: bounds ?? this.bounds,
        id: id,
        strokeColor: strokeColor ?? this.strokeColor,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        fillColor: fillColor ?? this.fillColor,
        clickable: clickable ?? this.clickable,
        zIndex: zIndex ?? this.zIndex,
        extra: identical(extra, _CopyArgument.omitted) ? this.extra : extra,
        onClick: identical(onClick, _omittedHandler) ? this.onClick : onClick,
        onAdded: identical(onAdded, _omittedHandler) ? this.onAdded : onAdded,
      );

  @override
  bool operator ==(Object other) =>
      other is RectangleState && polygon == other.polygon;

  @override
  int get hashCode => polygon.hashCode;
}

class RectangleEvent {
  const RectangleEvent({required this.state, required this.clicked});
  final RectangleState state;
  final GeoPointInterface clicked;
}

GeoRectBounds _copyBounds(GeoRectBounds bounds) =>
    GeoRectBounds(southWest: bounds.southWest, northEast: bounds.northEast);

List<GeoPointInterface> _corners(GeoRectBounds bounds) {
  final sw = bounds.southWest;
  final ne = bounds.northEast;
  if (sw == null || ne == null) return [];
  final west = sw.longitude;
  final east = ne.longitude < west ? ne.longitude + 360 : ne.longitude;
  return [
    GeoPoint.fromLatLong(sw.latitude, west),
    GeoPoint.fromLatLong(sw.latitude, east),
    GeoPoint.fromLatLong(ne.latitude, east),
    GeoPoint.fromLatLong(ne.latitude, west),
  ];
}
