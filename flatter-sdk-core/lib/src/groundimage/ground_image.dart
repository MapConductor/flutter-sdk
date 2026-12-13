import 'dart:typed_data';

import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import '../overlay_collector.dart';
import '../overlay_value_hash.dart';
import '../remote_image_loader.dart';
import '../remote_image_drawable.dart';
import '../state_mutation_signal.dart';
import '../tileserver/transparent_tile_png.dart';

// A private tear-off distinguishes an omitted handler from explicit null.
void _omittedHandler(Object _) {}

typedef OnGroundImageEventHandler = void Function(GroundImageEvent);
typedef OnGroundImageAddedHandler = void Function(GroundImageState);

enum _CopyArgument { omitted }

class GroundImageState implements ComponentState {
  GroundImageState({
    required GeoRectBounds bounds,
    required Uint8List image,
    double opacity = 1,
    int tileSize = 512,
    bool clickable = true,
    String? id,
    Object? extra,
    OnGroundImageEventHandler? onClick,
    OnGroundImageAddedHandler? onAdded,
  }) : this._(
          bounds: bounds,
          image: image,
          opacity: opacity,
          tileSize: tileSize,
          clickable: clickable,
          id: id,
          extra: extra,
          onClick: onClick,
          onAdded: onAdded,
        );

  GroundImageState._({
    required GeoRectBounds bounds,
    required Uint8List image,
    required double opacity,
    required int tileSize,
    required bool clickable,
    required String? id,
    required Object? extra,
    required OnGroundImageEventHandler? onClick,
    required this.onAdded,
    int? imageHash,
  })  : id = id ??
            combineOverlayHashes([
              bounds.hashCode,
              imageHash ?? image.hashCode,
              overlayFloatHash(opacity),
              tileSize,
              overlayValueHash(clickable),
              overlayValueHash(extra),
            ]).toString(),
        _image = image,
        _imageHash = imageHash ?? image.hashCode {
    _bounds = mutations.notifying(bounds);
    _opacity = mutations.notifying(opacity);
    _tileSize = mutations.notifying(tileSize);
    _clickable = mutations.notifying(clickable);
    _extra = mutations.notifying(extra);
    _onClick = mutations.notifying(onClick);
  }

  factory GroundImageState.fromUrl({
    required GeoRectBounds bounds,
    required String imageUrl,
    double opacity = 1,
    int tileSize = 512,
    bool clickable = true,
    String? id,
    Object? extra,
    OnGroundImageEventHandler? onClick,
    OnGroundImageAddedHandler? onAdded,
  }) =>
      GroundImageState._(
        bounds: bounds,
        image: transparentTilePng,
        opacity: opacity,
        tileSize: tileSize,
        clickable: clickable,
        id: id,
        extra: extra,
        onClick: onClick,
        onAdded: onAdded,
        imageHash: overlayValueHash(imageUrl),
      )..imageUrl = imageUrl;

  @override
  final String id;
  @override
  final mutations = StateMutationSignal();
  OnGroundImageAddedHandler? onAdded;

  late final MutableState<GeoRectBounds> _bounds;
  late final MutableState<double> _opacity;
  late final MutableState<int> _tileSize;
  late final MutableState<bool> _clickable;
  late final MutableState<Object?> _extra;
  late final MutableState<OnGroundImageEventHandler?> _onClick;

  Uint8List _image;
  int _imageHash;
  String? _imageUrl;

  Uint8List get image => _image;
  set image(Uint8List value) {
    if (_imageUrl == null && identical(_image, value)) return;
    _imageUrl = null;
    _image = value;
    _imageHash = value.hashCode;
    mutations.notifyMutated();
  }

  /// The image URL; null when built from bytes or after [image] was set.
  ///
  /// Setting it makes [image] transparent until the image arrives. A failed
  /// load stays transparent; a result for an older URL is dropped.
  String? get imageUrl => _imageUrl;
  set imageUrl(String? value) {
    if (_imageUrl == value) return;
    _imageUrl = value;
    if (value == null) {
      mutations.notifyMutated();
      return;
    }
    _image = UrlImageDrawable(value, null).bitmap;
    _imageHash = overlayValueHash(value);
    mutations.notifyMutated();
    RemoteImageLoader.load(value, (bitmap) {
      if (bitmap != null && _imageUrl == value) {
        _image = UrlImageDrawable(value, bitmap).bitmap;
        _imageHash =
            combineOverlayHashes([overlayValueHash(value), bitmap.hashCode]);
        mutations.notifyMutated();
      }
    });
  }

  GeoRectBounds get bounds => _bounds.value;
  set bounds(GeoRectBounds value) => _bounds.value = value;

  double get opacity => _opacity.value;
  set opacity(double value) => _opacity.value = value;

  int get tileSize => _tileSize.value;
  set tileSize(int value) => _tileSize.value = value;

  bool get clickable => _clickable.value;
  set clickable(bool value) => _clickable.value = value;

  Object? get extra => _extra.value;
  set extra(Object? value) => _extra.value = value;

  OnGroundImageEventHandler? get onClick => _onClick.value;
  set onClick(OnGroundImageEventHandler? value) => _onClick.value = value;

  GroundImageState copy({
    GeoRectBounds? bounds,
    Uint8List? image,
    double? opacity,
    int? tileSize,
    bool? clickable,
    String? id,
    Object? extra = _CopyArgument.omitted,
    OnGroundImageEventHandler? onClick = _omittedHandler,
    OnGroundImageAddedHandler? onAdded = _omittedHandler,
  }) {
    final url = identical(image ?? this.image, this.image) ? imageUrl : null;
    final copy = GroundImageState._(
      bounds: bounds ?? this.bounds,
      image: url == null ? image ?? this.image : transparentTilePng,
      opacity: opacity ?? this.opacity,
      tileSize: tileSize ?? this.tileSize,
      clickable: clickable ?? this.clickable,
      id: id,
      imageHash: url == null ? null : overlayValueHash(url),
      extra: identical(extra, _CopyArgument.omitted) ? this.extra : extra,
      onClick: identical(onClick, _omittedHandler) ? this.onClick : onClick,
      onAdded: identical(onAdded, _omittedHandler) ? this.onAdded : onAdded,
    );
    if (url != null) copy.imageUrl = url;
    return copy;
  }

  GroundImageFingerPrint fingerPrint() => GroundImageFingerPrint(
        id: overlayValueHash(id),
        bounds: bounds.hashCode,
        image: _imageHash,
        opacity: overlayFloatHash(opacity),
        tileSize: tileSize,
        extra: overlayValueHash(extra),
      );

  @override
  bool operator ==(Object other) =>
      other is GroundImageState && hashCode == other.hashCode;

  @override
  int get hashCode => fingerPrint().hashCode;
}

class GroundImageEvent {
  GroundImageEvent({required this.state, required GeoPoint? clicked})
      : clicked = clicked == null ? null : GeoPoint.from(clicked.wrap());
  final GroundImageState state;
  final GeoPoint? clicked;
}

class GroundImageFingerPrint {
  const GroundImageFingerPrint(
      {required this.id,
      required this.bounds,
      required this.image,
      required this.opacity,
      required this.tileSize,
      required this.extra});
  final int id;
  final int bounds;
  final int image;
  final int opacity;
  final int tileSize;
  final int extra;
  @override
  bool operator ==(Object other) =>
      other is GroundImageFingerPrint &&
      id == other.id &&
      bounds == other.bounds &&
      image == other.image &&
      opacity == other.opacity &&
      tileSize == other.tileSize &&
      extra == other.extra;
  @override
  int get hashCode =>
      combineOverlayHashes([id, bounds, image, opacity, tileSize, extra]);
}
