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
    String? id,
    int? zIndex,
    Object? extra,
    OnCircleEventHandler? onClick,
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
        _values = _Values(
          center: center,
          clickable: clickable,
          radiusMeters: radiusMeters,
          geodesic: geodesic,
          strokeColor: strokeColor,
          strokeWidth: strokeWidth,
          fillColor: fillColor,
          extra: extra,
          zIndex: zIndex,
          onClick: onClick,
        );

  @override
  final String id;

  @override
  final mutations = StateMutationSignal();

  OnCircleAddedHandler? onAdded;

  // One record per circle, rather than one per attribute.
  _Values _values;

  void _update(_Values next) {
    if (_values == next) return;
    _values = next.copyWith(
      revision: _values.revision + 1,
      changedFields: _values.changedFields | _values.difference(next),
    );
    mutations.notifyMutated();
  }

  GeoPointInterface get center => _values.center;
  set center(GeoPointInterface value) =>
      _update(_values.copyWith(center: value));

  bool get clickable => _values.clickable;
  set clickable(bool value) => _update(_values.copyWith(clickable: value));

  double get radiusMeters => _values.radiusMeters;
  set radiusMeters(double value) =>
      _update(_values.copyWith(radiusMeters: value));

  bool get geodesic => _values.geodesic;
  set geodesic(bool value) => _update(_values.copyWith(geodesic: value));

  Color get strokeColor => _values.strokeColor;
  set strokeColor(Color value) =>
      _update(_values.copyWith(strokeColor: value));

  double get strokeWidth => _values.strokeWidth;
  set strokeWidth(double value) =>
      _update(_values.copyWith(strokeWidth: value));

  Color get fillColor => _values.fillColor;
  set fillColor(Color value) => _update(_values.copyWith(fillColor: value));

  Object? get extra => _values.extra;
  set extra(Object? value) => _update(_values.copyWith(extra: () => value));

  int? get zIndex => _values.zIndex;
  set zIndex(int? value) => _update(_values.copyWith(zIndex: () => value));

  OnCircleEventHandler? get onClick => _values.onClick;
  set onClick(OnCircleEventHandler? value) =>
      _update(_values.copyWith(onClick: () => value));

  // An identity token avoids keeping removed states, callbacks and extra data alive.
  Object? _tileToken;
  int _tileRevision = -1;
  Object? get tileSnapshot {
    if (center.runtimeType != GeoPoint) return null;
    if (_tileRevision != _values.revision) {
      _tileRevision = _values.revision;
      _tileToken = Object();
    }
    return _tileToken;
  }

  Object captureValues() => _values;

  int changeMaskSince(Object snapshot, bool sameState) {
    final applied = snapshot as _Values;
    final current = _values;
    if (identical(current, applied)) return 0;
    return sameState && current.revision != applied.revision
        ? current.changedFields
        : applied.difference(current);
  }

  CircleFingerPrint snapshotFingerPrint(Object snapshot) =>
      _fingerPrint(snapshot as _Values);

  CircleState copy({
    GeoPointInterface? center,
    double? radiusMeters,
    bool? geodesic,
    bool? clickable,
    Color? strokeColor,
    double? strokeWidth,
    Color? fillColor,
    String? id,
    Object? zIndex = _CopyArgument.omitted,
    Object? extra = _CopyArgument.omitted,
    OnCircleEventHandler? onClick = _omittedHandler,
    OnCircleAddedHandler? onAdded = _omittedHandler,
  }) =>
      CircleState(
        center: center ?? this.center,
        radiusMeters: radiusMeters ?? this.radiusMeters,
        geodesic: geodesic ?? this.geodesic,
        clickable: clickable ?? this.clickable,
        strokeColor: strokeColor ?? this.strokeColor,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        fillColor: fillColor ?? this.fillColor,
        id: id,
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

  CircleFingerPrint fingerPrint() => _fingerPrint(_values);

  CircleFingerPrint _fingerPrint(_Values snapshot) => CircleFingerPrint(
        id: overlayValueHash(id),
        center: overlayValueHash(snapshot.center),
        radiusMeters: overlayDoubleHash(snapshot.radiusMeters),
        clickable: overlayValueHash(snapshot.clickable),
        geodesic: overlayValueHash(snapshot.geodesic),
        strokeColor: signedInt32(snapshot.strokeColor.toARGB32()),
        strokeWidth: overlayFloatHash(snapshot.strokeWidth),
        fillColor: signedInt32(snapshot.fillColor.toARGB32()),
        zIndex: overlayValueHash(snapshot.zIndex),
        extra: overlayValueHash(snapshot.extra),
      );
}

class _Values {
  const _Values({
    required this.center,
    required this.clickable,
    required this.radiusMeters,
    required this.geodesic,
    required this.strokeColor,
    required this.strokeWidth,
    required this.fillColor,
    required this.extra,
    required this.zIndex,
    required this.onClick,
    this.revision = 0,
    this.changedFields = 0,
  });

  final GeoPointInterface center;
  final bool clickable;
  final double radiusMeters;
  final bool geodesic;
  final Color strokeColor;
  final double strokeWidth;
  final Color fillColor;
  final Object? extra;
  final int? zIndex;
  final OnCircleEventHandler? onClick;
  final int revision;
  final int changedFields;

  _Values copyWith({
    GeoPointInterface? center,
    bool? clickable,
    double? radiusMeters,
    bool? geodesic,
    Color? strokeColor,
    double? strokeWidth,
    Color? fillColor,
    Object? Function()? extra,
    int? Function()? zIndex,
    OnCircleEventHandler? Function()? onClick,
    int? revision,
    int? changedFields,
  }) =>
      _Values(
        center: center ?? this.center,
        clickable: clickable ?? this.clickable,
        radiusMeters: radiusMeters ?? this.radiusMeters,
        geodesic: geodesic ?? this.geodesic,
        strokeColor: strokeColor ?? this.strokeColor,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        fillColor: fillColor ?? this.fillColor,
        extra: extra == null ? this.extra : extra(),
        zIndex: zIndex == null ? this.zIndex : zIndex(),
        onClick: onClick == null ? this.onClick : onClick(),
        revision: revision ?? this.revision,
        changedFields: changedFields ?? this.changedFields,
      );

  int difference(_Values other) {
    var mask = 0;
    if (center != other.center) mask |= 1 << 0;
    if (clickable != other.clickable) mask |= 1 << 3;
    if (radiusMeters != other.radiusMeters) mask |= 1 << 1;
    if (geodesic != other.geodesic) mask |= 1 << 2;
    if (strokeColor != other.strokeColor) mask |= 1 << 4;
    if (strokeWidth != other.strokeWidth) mask |= 1 << 5;
    if (fillColor != other.fillColor) mask |= 1 << 6;
    if (extra != other.extra) mask |= 1 << 7;
    if (zIndex != other.zIndex) mask |= 1 << 8;
    return mask;
  }

  @override
  bool operator ==(Object other) =>
      other is _Values &&
      center == other.center &&
      clickable == other.clickable &&
      radiusMeters == other.radiusMeters &&
      geodesic == other.geodesic &&
      strokeColor == other.strokeColor &&
      strokeWidth == other.strokeWidth &&
      fillColor == other.fillColor &&
      extra == other.extra &&
      zIndex == other.zIndex &&
      onClick == other.onClick &&
      revision == other.revision &&
      changedFields == other.changedFields;

  @override
  int get hashCode => Object.hash(center, clickable, radiusMeters, geodesic,
      strokeColor, strokeWidth, fillColor, extra, zIndex, onClick, revision,
      changedFields);
}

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
