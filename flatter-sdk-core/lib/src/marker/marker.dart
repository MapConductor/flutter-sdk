import 'dart:typed_data';

import '../features/geo_point.dart';
import 'dart:ui' show Offset, Size;
import '../overlay_collector.dart';
import '../state_mutation_signal.dart';
import 'marker_animation.dart';
import 'marker_icon.dart';

// A private tear-off distinguishes an omitted handler from explicit null.
void _omittedHandler(Object _) {}

typedef OnMarkerEventHandler = void Function(MarkerState);

enum _CopyArgument { omitted }

class MarkerState implements ComponentState {
  MarkerState({
    required GeoPointInterface position,
    String? id,
    this.extra,
    MarkerIconInterface? icon,
    MarkerAnimation? animation,
    int? zIndex,
    bool clickable = true,
    bool draggable = false,
    OnMarkerEventHandler? onClick,
    OnMarkerEventHandler? onDragStart,
    OnMarkerEventHandler? onDrag,
    OnMarkerEventHandler? onDragEnd,
    OnMarkerEventHandler? onAnimateStart,
    OnMarkerEventHandler? onAnimateEnd,
    this.onAdded,
  })  : id = id ??
            _markerId(position, extra, icon, clickable, draggable, animation),
        _position = position,
        _icon = icon,
        _animation = animation,
        _zIndex = zIndex,
        _clickable = clickable,
        _draggable = draggable,
        _onClick = onClick,
        _onDragStart = onDragStart,
        _onDrag = onDrag,
        _onDragEnd = onDragEnd,
        _onAnimateStart = onAnimateStart,
        _onAnimateEnd = onAnimateEnd {
    _redrawWhenImageLoaded(icon);
  }

  @override
  final String id;
  @override
  final mutations = StateMutationSignal();
  Object? extra;
  OnMarkerEventHandler? onAdded;

  GeoPointInterface _position;
  MarkerIconInterface? _icon;
  MarkerAnimation? _animation;
  int? _zIndex;
  bool _clickable;
  bool _draggable;
  OnMarkerEventHandler? _onClick;
  OnMarkerEventHandler? _onDragStart;
  OnMarkerEventHandler? _onDrag;
  OnMarkerEventHandler? _onDragEnd;
  OnMarkerEventHandler? _onAnimateStart;
  OnMarkerEventHandler? _onAnimateEnd;
  int _iconRevision = 0;

  int get iconRevisionValue => _iconRevision;

  void _write<T>(T previous, T next, void Function(T) store) {
    if (previous == next) return;
    store(next);
    mutations.notifyMutated();
  }

  MarkerIconInterface? get icon => _icon;
  set icon(MarkerIconInterface? value) {
    if (_icon == value) return;
    _icon = value;
    mutations.notifyMutated();
    _redrawWhenImageLoaded(value);
  }

  void _redrawWhenImageLoaded(MarkerIconInterface? icon) {
    if (icon is! ImageLoadingMarkerIcon) return;
    icon.whenImageLoaded(() {
      if (!identical(_icon, icon)) return;
      _iconRevision++;
      mutations.notifyMutated();
    });
  }

  void animate(MarkerAnimation? animation) =>
      _write(_animation, animation, (value) => _animation = value);

  MarkerAnimation? getAnimation() => _animation;

  GeoPointInterface get position => _position;
  set position(GeoPointInterface value) =>
      _write(_position, value, (next) => _position = next);

  int? get zIndex => _zIndex;
  set zIndex(int? value) => _write(_zIndex, value, (next) => _zIndex = next);

  bool get clickable => _clickable;
  set clickable(bool value) =>
      _write(_clickable, value, (next) => _clickable = next);

  bool get draggable => _draggable;
  set draggable(bool value) =>
      _write(_draggable, value, (next) => _draggable = next);

  OnMarkerEventHandler? get onClick => _onClick;
  set onClick(OnMarkerEventHandler? value) =>
      _write(_onClick, value, (next) => _onClick = next);

  OnMarkerEventHandler? get onDragStart => _onDragStart;
  set onDragStart(OnMarkerEventHandler? value) =>
      _write(_onDragStart, value, (next) => _onDragStart = next);

  OnMarkerEventHandler? get onDrag => _onDrag;
  set onDrag(OnMarkerEventHandler? value) =>
      _write(_onDrag, value, (next) => _onDrag = next);

  OnMarkerEventHandler? get onDragEnd => _onDragEnd;
  set onDragEnd(OnMarkerEventHandler? value) =>
      _write(_onDragEnd, value, (next) => _onDragEnd = next);

  OnMarkerEventHandler? get onAnimateStart => _onAnimateStart;
  set onAnimateStart(OnMarkerEventHandler? value) =>
      _write(_onAnimateStart, value, (next) => _onAnimateStart = next);

  OnMarkerEventHandler? get onAnimateEnd => _onAnimateEnd;
  set onAnimateEnd(OnMarkerEventHandler? value) =>
      _write(_onAnimateEnd, value, (next) => _onAnimateEnd = next);

  static const _omitted = _CopyArgument.omitted;

  /// Omitted nullable fields are copied. Passing null clears those fields.
  MarkerState copy({
    String? id,
    GeoPointInterface? position,
    Object? extra = _omitted,
    Object? icon = _omitted,
    Object? animation = _omitted,
    Object? zIndex = _omitted,
    bool? clickable,
    bool? draggable,
    OnMarkerEventHandler? onClick = _omittedHandler,
    OnMarkerEventHandler? onDragStart = _omittedHandler,
    OnMarkerEventHandler? onDrag = _omittedHandler,
    OnMarkerEventHandler? onDragEnd = _omittedHandler,
    OnMarkerEventHandler? onAnimateStart = _omittedHandler,
    OnMarkerEventHandler? onAnimateEnd = _omittedHandler,
    OnMarkerEventHandler? onAdded = _omittedHandler,
  }) =>
      MarkerState(
        id: id,
        position: position ?? this.position,
        extra: _copyValue(extra, this.extra),
        icon: _copyValue(icon, this.icon),
        animation: _copyValue(animation, _animation),
        zIndex: _copyValue(zIndex, this.zIndex),
        clickable: clickable ?? this.clickable,
        draggable: draggable ?? this.draggable,
        onClick: identical(onClick, _omittedHandler) ? this.onClick : onClick,
        onDragStart: identical(onDragStart, _omittedHandler)
            ? this.onDragStart
            : onDragStart,
        onDrag: identical(onDrag, _omittedHandler) ? this.onDrag : onDrag,
        onDragEnd:
            identical(onDragEnd, _omittedHandler) ? this.onDragEnd : onDragEnd,
        onAnimateStart: identical(onAnimateStart, _omittedHandler)
            ? this.onAnimateStart
            : onAnimateStart,
        onAnimateEnd: identical(onAnimateEnd, _omittedHandler)
            ? this.onAnimateEnd
            : onAnimateEnd,
        onAdded: identical(onAdded, _omittedHandler) ? this.onAdded : onAdded,
      );

  static T _copyValue<T>(Object? value, T current) =>
      identical(value, _omitted) ? current : value as T;

  @override
  bool operator ==(Object other) =>
      other is MarkerState && hashCode == other.hashCode;

  @override
  int get hashCode => _combine([
        _valueHash(extra),
        _valueHash(clickable),
        _valueHash(draggable),
        _valueHash(position.latitude),
        _valueHash(position.longitude),
        _valueHash(position.altitude),
        _valueHash(icon),
        _valueHash(zIndex),
      ]);

  MarkerFingerPrint fingerPrint() => MarkerFingerPrint(
        id: _valueHash(id),
        icon: _valueHash(icon),
        clickable: _valueHash(clickable),
        draggable: _valueHash(draggable),
        latitude: _valueHash(position.latitude),
        longitude: _valueHash(position.longitude),
        animation: _animation == null ? 1 : _valueHash(_animation),
        zIndex: _valueHash(zIndex),
      );
}

String _markerId(
        GeoPointInterface position,
        Object? extra,
        MarkerIconInterface? icon,
        bool clickable,
        bool draggable,
        MarkerAnimation? animation) =>
    _combine([
      position.hashCode,
      _valueHash(extra),
      _valueHash(icon),
      _valueHash(clickable),
      _valueHash(draggable),
      _valueHash(animation)
    ]).toString();

int _combine(Iterable<int> values) =>
    values.fold(0, (hash, value) => _int32(31 * hash + value));

int _int32(int value) {
  final unsigned = value % 4294967296;
  return unsigned >= 2147483648 ? unsigned - 4294967296 : unsigned;
}

int _valueHash(Object? value) {
  if (value == null) return 0;
  if (value is bool) return value ? 1231 : 1237;
  if (value is String) return _combine(value.codeUnits);
  if (value is double) {
    if (value.isNaN) return 2146959360;
    final data = ByteData(8)..setFloat64(0, value);
    return _int32(data.getUint32(0) ^ data.getUint32(4));
  }
  if (value is int) return _int32(value);
  return value.hashCode;
}

class BitmapIcon {
  BitmapIcon(
      {required Uint8List bitmap, required this.anchor, required this.size})
      : bitmap = Uint8List.fromList(bitmap);

  /// PNG bytes supplied by the platform renderer.
  final Uint8List bitmap;
  final Offset anchor;
  final Size size;

  Uint8List toByteArray() => Uint8List.fromList(bitmap);
}

class MarkerFingerPrint {
  const MarkerFingerPrint({
    required this.id,
    required this.icon,
    required this.clickable,
    required this.draggable,
    required this.latitude,
    required this.longitude,
    required this.animation,
    required this.zIndex,
  });

  final int id;
  final int? icon;
  final int clickable;
  final int draggable;
  final int latitude;
  final int longitude;
  final int? animation;
  final int zIndex;

  @override
  bool operator ==(Object other) =>
      other is MarkerFingerPrint &&
      id == other.id &&
      icon == other.icon &&
      clickable == other.clickable &&
      draggable == other.draggable &&
      latitude == other.latitude &&
      longitude == other.longitude &&
      animation == other.animation &&
      zIndex == other.zIndex;

  @override
  int get hashCode => Object.hash(
      id, icon, clickable, draggable, latitude, longitude, animation, zIndex);
}
