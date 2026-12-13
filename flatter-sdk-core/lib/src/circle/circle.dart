import 'dart:ui' show Color;

import '../features/geo_point.dart';
import '../overlay_collector.dart';
import '../overlay_value_hash.dart';
import '../state_mutation_signal.dart';

enum _CopyArgument { omitted }

// A private tear-off distinguishes an omitted handler from explicit null.
void _omittedHandler(Object _) {}

typedef OnCircleEventHandler = void Function(CircleEvent);
typedef OnCircleAddedHandler = void Function(CircleState);

class CircleState implements ComponentState {
  CircleState({
    required GeoPointInterface center,
    required double radiusMeters,
    bool geodesic = true,
    bool clickable = true,
    Color strokeColor = const Color(0xffff0000),
    double strokeWidth = 1,
    Color fillColor = const Color(0x7fffffff),
    int? zIndex,
    Object? extra,
    OnCircleEventHandler? onClick,
    String? id,
    this.onAdded,
  })  : id = id ??
            combineOverlayHashes([
              overlayValueHash(center),
              overlayDoubleHash(radiusMeters),
              overlayValueHash(clickable),
              overlayValueHash(geodesic),
              overlayValueHash(extra),
              signedInt32(strokeColor.toARGB32()),
              overlayFloatHash(strokeWidth),
              signedInt32(fillColor.toARGB32()),
              overlayValueHash(zIndex)
            ]).toString(),
        _center = center,
        _radiusMeters = radiusMeters,
        _geodesic = geodesic,
        _clickable = clickable,
        _strokeColor = strokeColor,
        _strokeWidth = strokeWidth,
        _fillColor = fillColor,
        _zIndex = zIndex,
        _extra = extra,
        _onClick = onClick;

  @override
  final String id;

  @override
  final mutations = StateMutationSignal();

  OnCircleAddedHandler? onAdded;
  GeoPointInterface _center;
  double _radiusMeters;
  bool _geodesic;
  bool _clickable;
  Color _strokeColor;
  double _strokeWidth;
  Color _fillColor;
  int? _zIndex;
  Object? _extra;
  OnCircleEventHandler? _onClick;

  int _revision = 0;
  int _changedFields = 0;

  GeoPointInterface get center => _center;
  set center(GeoPointInterface value) {
    if (_center == value) return;
    _center = value;
    _revision++;
    _changedFields |= 1 << 0;
    mutations.notifyMutated();
  }

  double get radiusMeters => _radiusMeters;
  set radiusMeters(double value) {
    if (_radiusMeters == value) return;
    _radiusMeters = value;
    _revision++;
    _changedFields |= 1 << 1;
    mutations.notifyMutated();
  }

  bool get geodesic => _geodesic;
  set geodesic(bool value) {
    if (_geodesic == value) return;
    _geodesic = value;
    _revision++;
    _changedFields |= 1 << 2;
    mutations.notifyMutated();
  }

  bool get clickable => _clickable;
  set clickable(bool value) {
    if (_clickable == value) return;
    _clickable = value;
    _revision++;
    _changedFields |= 1 << 3;
    mutations.notifyMutated();
  }

  Color get strokeColor => _strokeColor;
  set strokeColor(Color value) {
    if (_strokeColor == value) return;
    _strokeColor = value;
    _revision++;
    _changedFields |= 1 << 4;
    mutations.notifyMutated();
  }

  double get strokeWidth => _strokeWidth;
  set strokeWidth(double value) {
    if (_strokeWidth == value) return;
    _strokeWidth = value;
    _revision++;
    _changedFields |= 1 << 5;
    mutations.notifyMutated();
  }

  Color get fillColor => _fillColor;
  set fillColor(Color value) {
    if (_fillColor == value) return;
    _fillColor = value;
    _revision++;
    _changedFields |= 1 << 6;
    mutations.notifyMutated();
  }

  int? get zIndex => _zIndex;
  set zIndex(int? value) {
    if (_zIndex == value) return;
    _zIndex = value;
    _revision++;
    _changedFields |= 1 << 8;
    mutations.notifyMutated();
  }

  Object? get extra => _extra;
  set extra(Object? value) {
    if (_extra == value) return;
    _extra = value;
    _revision++;
    _changedFields |= 1 << 7;
    mutations.notifyMutated();
  }

  OnCircleEventHandler? get onClick => _onClick;
  set onClick(OnCircleEventHandler? value) {
    if (_onClick == value) return;
    _onClick = value;
    _revision++;
    mutations.notifyMutated();
  }

  // An identity token avoids keeping removed states, callbacks and extra data alive.
  Object? _tileToken;
  int _tileRevision = -1;
  Object? get tileSnapshot {
    if (center.runtimeType != GeoPoint) return null;
    if (_tileRevision != _revision) {
      _tileRevision = _revision;
      _tileToken = Object();
    }
    return _tileToken;
  }

  Object captureValues() => (
        center: center,
        radiusMeters: radiusMeters,
        geodesic: geodesic,
        clickable: clickable,
        strokeColor: strokeColor,
        strokeWidth: strokeWidth,
        fillColor: fillColor,
        extra: extra,
        zIndex: zIndex,
        revision: _revision
      );

  int changeMaskSince(Object snapshot, bool sameState) {
    final applied = snapshot as _CircleValues;
    if (sameState && applied.revision != _revision) return _changedFields;
    var mask = 0;
    if (applied.center != center) mask |= 1 << 0;
    if (applied.radiusMeters != radiusMeters) mask |= 1 << 1;
    if (applied.geodesic != geodesic) mask |= 1 << 2;
    if (applied.clickable != clickable) mask |= 1 << 3;
    if (applied.strokeColor != strokeColor) mask |= 1 << 4;
    if (applied.strokeWidth != strokeWidth) mask |= 1 << 5;
    if (applied.fillColor != fillColor) mask |= 1 << 6;
    if (applied.extra != extra) mask |= 1 << 7;
    if (applied.zIndex != zIndex) mask |= 1 << 8;
    return mask;
  }

  CircleFingerPrint snapshotFingerPrint(Object snapshot) {
    final values = snapshot as _CircleValues;
    return CircleFingerPrint(
      id: overlayValueHash(id),
      center: overlayValueHash(values.center),
      radiusMeters: overlayDoubleHash(values.radiusMeters),
      clickable: overlayValueHash(values.clickable),
      geodesic: overlayValueHash(values.geodesic),
      strokeColor: signedInt32(values.strokeColor.toARGB32()),
      strokeWidth: overlayFloatHash(values.strokeWidth),
      fillColor: signedInt32(values.fillColor.toARGB32()),
      zIndex: overlayValueHash(values.zIndex),
      extra: overlayValueHash(values.extra),
    );
  }

  CircleState copy({
    String? id,
    GeoPointInterface? center,
    double? radiusMeters,
    bool? geodesic,
    bool? clickable,
    Color? strokeColor,
    double? strokeWidth,
    Color? fillColor,
    Object? zIndex = _CopyArgument.omitted,
    Object? extra = _CopyArgument.omitted,
    OnCircleEventHandler? onClick = _omittedHandler,
    OnCircleAddedHandler? onAdded = _omittedHandler,
  }) =>
      CircleState(
        id: id,
        center: center ?? this.center,
        radiusMeters: radiusMeters ?? this.radiusMeters,
        geodesic: geodesic ?? this.geodesic,
        clickable: clickable ?? this.clickable,
        strokeColor: strokeColor ?? this.strokeColor,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        fillColor: fillColor ?? this.fillColor,
        zIndex: identical(zIndex, _CopyArgument.omitted)
            ? this.zIndex
            : zIndex as int?,
        extra: identical(extra, _CopyArgument.omitted) ? this.extra : extra,
        onClick: identical(onClick, _omittedHandler) ? this.onClick : onClick,
        onAdded: identical(onAdded, _omittedHandler) ? this.onAdded : onAdded,
      );

  @override
  bool operator ==(Object other) =>
      other is CircleState && hashCode == other.hashCode;

  @override
  int get hashCode => combineOverlayHashes([
        overlayValueHash(extra),
        overlayValueHash(center),
        overlayValueHash(clickable),
        overlayValueHash(geodesic),
        overlayDoubleHash(radiusMeters),
        signedInt32(strokeColor.toARGB32()),
        overlayFloatHash(strokeWidth),
        signedInt32(fillColor.toARGB32()),
        overlayValueHash(zIndex)
      ]);

  CircleFingerPrint fingerPrint() => CircleFingerPrint(
        id: overlayValueHash(id),
        center: overlayValueHash(center),
        radiusMeters: overlayDoubleHash(radiusMeters),
        clickable: overlayValueHash(clickable),
        geodesic: overlayValueHash(geodesic),
        strokeColor: signedInt32(strokeColor.toARGB32()),
        strokeWidth: overlayFloatHash(strokeWidth),
        fillColor: signedInt32(fillColor.toARGB32()),
        zIndex: overlayValueHash(zIndex),
        extra: overlayValueHash(extra),
      );
}

typedef _CircleValues = ({
  GeoPointInterface center,
  double radiusMeters,
  bool geodesic,
  bool clickable,
  Color strokeColor,
  double strokeWidth,
  Color fillColor,
  Object? extra,
  int? zIndex,
  int revision
});

class CircleEvent {
  CircleEvent({required this.state, required GeoPointInterface clicked})
      : clicked = clicked.wrap();
  final CircleState state;
  final GeoPointInterface clicked;
}

class CircleFingerPrint {
  const CircleFingerPrint(
      {required this.id,
      required this.center,
      required this.radiusMeters,
      required this.clickable,
      required this.geodesic,
      required this.strokeColor,
      required this.strokeWidth,
      required this.fillColor,
      required this.zIndex,
      required this.extra});
  final int id;
  final int center;
  final int radiusMeters;
  final int clickable;
  final int geodesic;
  final int strokeColor;
  final int strokeWidth;
  final int fillColor;
  final int zIndex;
  final int extra;

  @override
  bool operator ==(Object other) =>
      other is CircleFingerPrint &&
      id == other.id &&
      center == other.center &&
      radiusMeters == other.radiusMeters &&
      clickable == other.clickable &&
      geodesic == other.geodesic &&
      strokeColor == other.strokeColor &&
      strokeWidth == other.strokeWidth &&
      fillColor == other.fillColor &&
      zIndex == other.zIndex &&
      extra == other.extra;

  @override
  int get hashCode => Object.hash(id, center, radiusMeters, clickable, geodesic,
      strokeColor, strokeWidth, fillColor, zIndex, extra);
}
