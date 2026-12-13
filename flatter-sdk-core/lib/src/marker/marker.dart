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
        _values = _Values(
          position: position,
          icon: icon,
          animation: animation,
          zIndex: zIndex,
          clickable: clickable,
          draggable: draggable,
          onClick: onClick,
          onDragStart: onDragStart,
          onDrag: onDrag,
          onDragEnd: onDragEnd,
          onAnimateStart: onAnimateStart,
          onAnimateEnd: onAnimateEnd,
        ) {
    _redrawWhenImageLoaded(icon);
  }

  @override
  final String id;
  @override
  final mutations = StateMutationSignal();
  Object? extra;
  OnMarkerEventHandler? onAdded;

  // One record per marker rather than one field per attribute, as in
  // CircleState.
  _Values _values;

  // A write compares only the field written.
  void _write(_Values? Function(_Values) next) {
    final value = next(_values);
    if (value == null) return;
    _values = value;
    mutations.notifyMutated();
  }

  int get iconRevisionValue => _values.iconRevision;

  MarkerIconInterface? get icon => _values.icon;
  set icon(MarkerIconInterface? value) {
    final changed = _values.icon != value;
    _write((it) => it.icon == value ? null : it.copyWith(icon: () => value));
    if (changed) _redrawWhenImageLoaded(value);
  }

  bool get clickable => _values.clickable;
  set clickable(bool value) => _write(
      (it) => it.clickable == value ? null : it.copyWith(clickable: value));

  bool get draggable => _values.draggable;
  set draggable(bool value) => _write(
      (it) => it.draggable == value ? null : it.copyWith(draggable: value));

  OnMarkerEventHandler? get onClick => _values.onClick;
  set onClick(OnMarkerEventHandler? value) => _write((it) =>
      it.onClick == value ? null : it.copyWith(onClick: () => value));

  OnMarkerEventHandler? get onDragStart => _values.onDragStart;
  set onDragStart(OnMarkerEventHandler? value) => _write((it) =>
      it.onDragStart == value ? null : it.copyWith(onDragStart: () => value));

  OnMarkerEventHandler? get onDrag => _values.onDrag;
  set onDrag(OnMarkerEventHandler? value) => _write(
      (it) => it.onDrag == value ? null : it.copyWith(onDrag: () => value));

  OnMarkerEventHandler? get onDragEnd => _values.onDragEnd;
  set onDragEnd(OnMarkerEventHandler? value) => _write((it) =>
      it.onDragEnd == value ? null : it.copyWith(onDragEnd: () => value));

  OnMarkerEventHandler? get onAnimateStart => _values.onAnimateStart;
  set onAnimateStart(OnMarkerEventHandler? value) => _write((it) =>
      it.onAnimateStart == value
          ? null
          : it.copyWith(onAnimateStart: () => value));

  OnMarkerEventHandler? get onAnimateEnd => _values.onAnimateEnd;
  set onAnimateEnd(OnMarkerEventHandler? value) => _write((it) =>
      it.onAnimateEnd == value ? null : it.copyWith(onAnimateEnd: () => value));

  int? get zIndex => _values.zIndex;
  set zIndex(int? value) => _write(
      (it) => it.zIndex == value ? null : it.copyWith(zIndex: () => value));

  /// Makes a redraw when the image of an icon still loading arrives, provided
  /// the icon is still attached then.
  void _redrawWhenImageLoaded(MarkerIconInterface? icon) {
    if (icon is! ImageLoadingMarkerIcon) return;
    icon.whenImageLoaded(() {
      _write((it) => !identical(it.icon, icon)
          ? null
          : it.copyWith(iconRevision: it.iconRevision + 1));
    });
  }

  void animate(MarkerAnimation? animation) => _write((it) =>
      it.animation == animation
          ? null
          : it.copyWith(animation: () => animation));

  MarkerAnimation? getAnimation() => _values.animation;

  GeoPointInterface get position => _values.position;
  set position(GeoPointInterface value) => _write(
      (it) => it.position == value ? null : it.copyWith(position: value));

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
        animation: _copyValue(animation, getAnimation()),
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
        animation: getAnimation() == null ? 1 : _valueHash(getAnimation()),
        zIndex: _valueHash(zIndex),
      );
}

class _Values {
  const _Values({
    required this.position,
    required this.icon,
    required this.animation,
    required this.zIndex,
    required this.clickable,
    required this.draggable,
    required this.onClick,
    required this.onDragStart,
    required this.onDrag,
    required this.onDragEnd,
    required this.onAnimateStart,
    required this.onAnimateEnd,
    this.iconRevision = 0,
  });

  final GeoPointInterface position;
  final MarkerIconInterface? icon;
  final MarkerAnimation? animation;
  final int? zIndex;
  final bool clickable;
  final bool draggable;
  final OnMarkerEventHandler? onClick;
  final OnMarkerEventHandler? onDragStart;
  final OnMarkerEventHandler? onDrag;
  final OnMarkerEventHandler? onDragEnd;
  final OnMarkerEventHandler? onAnimateStart;
  final OnMarkerEventHandler? onAnimateEnd;

  /// What `iconRevision` reads. Grows each time a URL image arrives.
  final int iconRevision;

  _Values copyWith({
    GeoPointInterface? position,
    MarkerIconInterface? Function()? icon,
    MarkerAnimation? Function()? animation,
    int? Function()? zIndex,
    bool? clickable,
    bool? draggable,
    OnMarkerEventHandler? Function()? onClick,
    OnMarkerEventHandler? Function()? onDragStart,
    OnMarkerEventHandler? Function()? onDrag,
    OnMarkerEventHandler? Function()? onDragEnd,
    OnMarkerEventHandler? Function()? onAnimateStart,
    OnMarkerEventHandler? Function()? onAnimateEnd,
    int? iconRevision,
  }) =>
      _Values(
        position: position ?? this.position,
        icon: icon == null ? this.icon : icon(),
        animation: animation == null ? this.animation : animation(),
        zIndex: zIndex == null ? this.zIndex : zIndex(),
        clickable: clickable ?? this.clickable,
        draggable: draggable ?? this.draggable,
        onClick: onClick == null ? this.onClick : onClick(),
        onDragStart: onDragStart == null ? this.onDragStart : onDragStart(),
        onDrag: onDrag == null ? this.onDrag : onDrag(),
        onDragEnd: onDragEnd == null ? this.onDragEnd : onDragEnd(),
        onAnimateStart:
            onAnimateStart == null ? this.onAnimateStart : onAnimateStart(),
        onAnimateEnd: onAnimateEnd == null ? this.onAnimateEnd : onAnimateEnd(),
        iconRevision: iconRevision ?? this.iconRevision,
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
