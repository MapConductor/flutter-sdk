import 'dart:ui' show Color;

import '../features/geo_point.dart';
import '../overlay_collector.dart';
import '../overlay_value_hash.dart';
import '../state_mutation_signal.dart';

enum _CopyArgument { omitted }

// A private tear-off distinguishes an omitted handler from explicit null.
void _omittedHandler(Object _) {}

typedef OnPolygonEventHandler = void Function(PolygonEvent);
typedef OnPolygonAddedHandler = void Function(PolygonState);

class PolygonState implements ComponentState {
  PolygonState({
    required List<GeoPointInterface> points,
    List<List<GeoPointInterface>> holes = const [],
    Color strokeColor = const Color(0xff000000),
    double strokeWidth = 1,
    Color fillColor = const Color(0x00000000),
    bool geodesic = false,
    bool clickable = true,
    int zIndex = 0,
    Object? extra,
    OnPolygonEventHandler? onClick,
    String? id,
    this.onAdded,
  })  : id = id ??
            combineOverlayHashes([
              overlayListHash(points),
              combineOverlayHashes(holes.map((ring) => overlayListHash(ring))),
              signedInt32(strokeColor.toARGB32()),
              overlayFloatHash(strokeWidth),
              signedInt32(fillColor.toARGB32()),
              overlayValueHash(geodesic),
              overlayValueHash(clickable),
              overlayValueHash(extra)
            ]).toString(),
        _points = points,
        _holes = holes,
        _strokeColor = strokeColor,
        _strokeWidth = strokeWidth,
        _fillColor = fillColor,
        _geodesic = geodesic,
        _clickable = clickable,
        _zIndex = zIndex,
        _extra = extra,
        _onClick = onClick;

  @override
  final String id;

  @override
  final mutations = StateMutationSignal();

  OnPolygonAddedHandler? onAdded;
  List<GeoPointInterface> _points;
  List<List<GeoPointInterface>> _holes;
  Color _strokeColor;
  double _strokeWidth;
  Color _fillColor;
  bool _geodesic;
  bool _clickable;
  int _zIndex;
  Object? _extra;
  OnPolygonEventHandler? _onClick;

  List<GeoPointInterface> get points => _points;
  set points(List<GeoPointInterface> value) {
    if (overlayListEquals(_points, value)) return;
    _points = value;
    mutations.notifyMutated();
  }

  List<List<GeoPointInterface>> get holes => _holes;
  set holes(List<List<GeoPointInterface>> value) {
    if (overlayListEquals(_holes, value, overlayListEquals)) return;
    _holes = value;
    mutations.notifyMutated();
  }

  Color get strokeColor => _strokeColor;
  set strokeColor(Color value) {
    if (_strokeColor == value) return;
    _strokeColor = value;
    mutations.notifyMutated();
  }

  double get strokeWidth => _strokeWidth;
  set strokeWidth(double value) {
    if (_strokeWidth == value) return;
    _strokeWidth = value;
    mutations.notifyMutated();
  }

  Color get fillColor => _fillColor;
  set fillColor(Color value) {
    if (_fillColor == value) return;
    _fillColor = value;
    mutations.notifyMutated();
  }

  bool get geodesic => _geodesic;
  set geodesic(bool value) {
    if (_geodesic == value) return;
    _geodesic = value;
    mutations.notifyMutated();
  }

  bool get clickable => _clickable;
  set clickable(bool value) {
    if (_clickable == value) return;
    _clickable = value;
    mutations.notifyMutated();
  }

  int get zIndex => _zIndex;
  set zIndex(int value) {
    if (_zIndex == value) return;
    _zIndex = value;
    mutations.notifyMutated();
  }

  Object? get extra => _extra;
  set extra(Object? value) {
    if (_extra == value) return;
    _extra = value;
    mutations.notifyMutated();
  }

  OnPolygonEventHandler? get onClick => _onClick;
  set onClick(OnPolygonEventHandler? value) {
    if (_onClick == value) return;
    _onClick = value;
    mutations.notifyMutated();
  }

  PolygonState copy({
    String? id,
    List<GeoPointInterface>? points,
    List<List<GeoPointInterface>>? holes,
    Color? strokeColor,
    double? strokeWidth,
    Color? fillColor,
    bool? geodesic,
    bool? clickable,
    int? zIndex,
    Object? extra = _CopyArgument.omitted,
    OnPolygonEventHandler? onClick = _omittedHandler,
    OnPolygonAddedHandler? onAdded = _omittedHandler,
  }) =>
      PolygonState(
        id: id,
        points: points ?? this.points,
        holes: holes ?? this.holes,
        strokeColor: strokeColor ?? this.strokeColor,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        fillColor: fillColor ?? this.fillColor,
        geodesic: geodesic ?? this.geodesic,
        clickable: clickable ?? this.clickable,
        zIndex: zIndex ?? this.zIndex,
        extra: identical(extra, _CopyArgument.omitted) ? this.extra : extra,
        onClick: identical(onClick, _omittedHandler) ? this.onClick : onClick,
        onAdded: identical(onAdded, _omittedHandler) ? this.onAdded : onAdded,
      );

  @override
  bool operator ==(Object other) =>
      other is PolygonState && hashCode == other.hashCode;

  @override
  int get hashCode => combineOverlayHashes([
        overlayValueHash(extra),
        signedInt32(strokeColor.toARGB32()),
        overlayFloatHash(strokeWidth),
        signedInt32(fillColor.toARGB32()),
        overlayValueHash(geodesic),
        overlayValueHash(clickable),
        zIndex,
        overlayListHash(points, seed: 1),
        combineOverlayHashes(
            holes.map((ring) => overlayListHash(ring, seed: 1)),
            seed: 1)
      ]);

  PolygonFingerPrint fingerPrint() => PolygonFingerPrint(
        id: overlayValueHash(id),
        strokeColor: signedInt32(strokeColor.toARGB32()),
        strokeWidth: overlayFloatHash(strokeWidth),
        fillColor: signedInt32(fillColor.toARGB32()),
        geodesic: overlayValueHash(geodesic),
        zIndex: zIndex,
        points: overlayListHash(points),
        holes: combineOverlayHashes(holes.map((ring) => overlayListHash(ring))),
        extra: overlayValueHash(extra),
      );
}

class PolygonEvent {
  PolygonEvent({required this.state, required GeoPointInterface clicked})
      : clicked = clicked.wrap();
  final PolygonState state;
  final GeoPointInterface clicked;
}

class PolygonFingerPrint {
  const PolygonFingerPrint(
      {required this.id,
      required this.strokeColor,
      required this.strokeWidth,
      required this.fillColor,
      required this.geodesic,
      required this.zIndex,
      required this.points,
      required this.holes,
      required this.extra});
  final int id;
  final int strokeColor;
  final int strokeWidth;
  final int fillColor;
  final int geodesic;
  final int zIndex;
  final int points;
  final int holes;
  final int extra;

  @override
  bool operator ==(Object other) =>
      other is PolygonFingerPrint &&
      id == other.id &&
      strokeColor == other.strokeColor &&
      strokeWidth == other.strokeWidth &&
      fillColor == other.fillColor &&
      geodesic == other.geodesic &&
      zIndex == other.zIndex &&
      points == other.points &&
      holes == other.holes &&
      extra == other.extra;

  @override
  int get hashCode => Object.hash(id, strokeColor, strokeWidth, fillColor,
      geodesic, zIndex, points, holes, extra);
}
