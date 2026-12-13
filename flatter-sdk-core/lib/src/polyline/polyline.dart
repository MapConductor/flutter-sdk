import 'dart:ui' show Color;

import '../features/geo_point.dart';
import '../overlay_collector.dart';
import '../overlay_value_hash.dart';
import '../state_mutation_signal.dart';

enum _CopyArgument { omitted }

// A private tear-off distinguishes an omitted handler from explicit null.
void _omittedHandler(Object _) {}

typedef OnPolylineEventHandler = void Function(PolylineEvent);
typedef OnPolylineAddedHandler = void Function(PolylineState);

class PolylineState implements ComponentState {
  PolylineState({
    required List<GeoPointInterface> points,
    Color strokeColor = const Color(0xff000000),
    double strokeWidth = 1,
    bool geodesic = false,
    bool clickable = true,
    int zIndex = 0,
    Object? extra,
    OnPolylineEventHandler? onClick,
    String? id,
    this.onAdded,
  })  : id = id ??
            combineOverlayHashes([
              overlayListHash(points),
              signedInt32(strokeColor.toARGB32()),
              overlayFloatHash(strokeWidth),
              overlayValueHash(geodesic),
              overlayValueHash(clickable),
              overlayValueHash(extra)
            ]).toString(),
        _points = points,
        _strokeColor = strokeColor,
        _strokeWidth = strokeWidth,
        _geodesic = geodesic,
        _clickable = clickable,
        _zIndex = zIndex,
        _extra = extra,
        _onClick = onClick;

  @override
  final String id;

  @override
  final mutations = StateMutationSignal();

  OnPolylineAddedHandler? onAdded;
  List<GeoPointInterface> _points;
  Color _strokeColor;
  double _strokeWidth;
  bool _geodesic;
  bool _clickable;
  int _zIndex;
  Object? _extra;
  OnPolylineEventHandler? _onClick;

  List<GeoPointInterface> get points => _points;
  set points(List<GeoPointInterface> value) {
    if (overlayListEquals(_points, value)) return;
    _points = value;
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

  OnPolylineEventHandler? get onClick => _onClick;
  set onClick(OnPolylineEventHandler? value) {
    if (_onClick == value) return;
    _onClick = value;
    mutations.notifyMutated();
  }

  PolylineState copy({
    String? id,
    List<GeoPointInterface>? points,
    Color? strokeColor,
    double? strokeWidth,
    bool? geodesic,
    bool? clickable,
    int? zIndex,
    Object? extra = _CopyArgument.omitted,
    OnPolylineEventHandler? onClick = _omittedHandler,
    OnPolylineAddedHandler? onAdded = _omittedHandler,
  }) =>
      PolylineState(
        id: id,
        points: points ?? this.points,
        strokeColor: strokeColor ?? this.strokeColor,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        geodesic: geodesic ?? this.geodesic,
        clickable: clickable ?? this.clickable,
        zIndex: zIndex ?? this.zIndex,
        extra: identical(extra, _CopyArgument.omitted) ? this.extra : extra,
        onClick: identical(onClick, _omittedHandler) ? this.onClick : onClick,
        onAdded: identical(onAdded, _omittedHandler) ? this.onAdded : onAdded,
      );

  @override
  bool operator ==(Object other) =>
      other is PolylineState && hashCode == other.hashCode;

  @override
  int get hashCode => combineOverlayHashes([
        overlayValueHash(extra),
        signedInt32(strokeColor.toARGB32()),
        overlayFloatHash(strokeWidth),
        overlayValueHash(geodesic),
        overlayValueHash(clickable),
        zIndex,
        overlayListHash(points)
      ]);

  PolylineFingerPrint fingerPrint() => PolylineFingerPrint(
        id: overlayValueHash(id),
        strokeColor: signedInt32(strokeColor.toARGB32()),
        strokeWidth: overlayFloatHash(strokeWidth),
        geodesic: overlayValueHash(geodesic),
        zIndex: zIndex,
        points: overlayListHash(points),
        extra: overlayValueHash(extra),
      );
}

class PolylineEvent {
  PolylineEvent({required this.state, required GeoPointInterface clicked})
      : clicked = clicked.wrap();
  final PolylineState state;
  final GeoPointInterface clicked;
}

class PolylineFingerPrint {
  const PolylineFingerPrint(
      {required this.id,
      required this.strokeColor,
      required this.strokeWidth,
      required this.geodesic,
      required this.zIndex,
      required this.points,
      required this.extra});
  final int id;
  final int strokeColor;
  final int strokeWidth;
  final int geodesic;
  final int zIndex;
  final int points;
  final int extra;

  @override
  bool operator ==(Object other) =>
      other is PolylineFingerPrint &&
      id == other.id &&
      strokeColor == other.strokeColor &&
      strokeWidth == other.strokeWidth &&
      geodesic == other.geodesic &&
      zIndex == other.zIndex &&
      points == other.points &&
      extra == other.extra;

  @override
  int get hashCode => Object.hash(
      id, strokeColor, strokeWidth, geodesic, zIndex, points, extra);
}
