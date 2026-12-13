part of 'default_marker_icon.dart';

/// The layout and anchors are synchronous. Await [ready] for PNG bytes, or
/// attach to MarkerState to receive the image-loading notification.
abstract class AbstractDefaultIcon extends AbstractMarkerIcon
    implements RasterizedMarkerIcon, MarkerIconWithExtent, MarkerTileIconParts {
  static const DEFAULT_LABEL_POSITION = IconLabelLayout.defaultLabelPosition;
  static const DEFAULT_LABEL_WRITING_MODE =
      IconLabelLayout.defaultLabelWritingMode;
  static (int, int) parseLabelPosition(String position) =>
      IconLabelLayout.parseLabelPosition(position);

  AbstractDefaultIcon({
    this.fillColor = const ui.Color(0xffff0000),
    this.strokeColor = _white,
    this.strokeWidth = 1,
    this.scale = 1,
    this.label,
    this.labelTextColor = _black,
    this.labelTextSize = 18,
    this.labelTypeFace,
    this.labelStrokeColor = _white,
    this.labelPosition = DEFAULT_LABEL_POSITION,
    this.labelWritingMode = DEFAULT_LABEL_WRITING_MODE,
    Offset infoAnchor = _top,
    Offset anchor = _tip,
    this.iconSize = 48,
    this.debug = false,
    this.square = false,
    this.asset,
    this.image,
    this.imageUrl,
    double? pixelRatio,
  }) : requestedInfoAnchor = infoAnchor,
       requestedAnchor = anchor,
       pixelRatio =
           pixelRatio ??
           ui.PlatformDispatcher.instance.views.firstOrNull?.devicePixelRatio ??
           1 {
    if (scale <= 0 ||
        iconSize <= 0 ||
        this.pixelRatio <= 0 ||
        labelTextSize <= 0 ||
        strokeWidth < 0)
      throw ArgumentError('Invalid marker dimensions');
    if ([asset, image, imageUrl].whereType<Object>().length > 1) {
      throw ArgumentError('Specify only one image source');
    }
    ready = _render();
    if (imageUrl != null) _download = _loadRemote(imageUrl!);
  }
  final ui.Color fillColor, strokeColor, labelTextColor, labelStrokeColor;
  final double strokeWidth, labelTextSize, pixelRatio;
  @override
  final double iconSize, scale;
  @override
  final bool debug;
  final String? label, labelTypeFace, asset;
  final String labelPosition, labelWritingMode;
  final Offset requestedInfoAnchor, requestedAnchor;
  final bool square;
  final Uint8List? image;
  final String? imageUrl;
  RemoteImageDrawable? _drawable;
  Uint8List? get _remote => _drawable?.bitmap;
  Future<bool>? _download;
  Future<bool> _loadRemote(String url) async {
    try {
      await ready;
      _drawable = RemoteImageDrawable(url);
      final bytes = await _drawable!.loaded;
      if (bytes == null) return false;
      await _render();
      return true;
    } on Exception {
      // Retain the transparent image and its label on failure.
      return false;
    } finally {
      _download = null;
    }
  }

  late final Future<AbstractDefaultIcon> ready;
  late final int size = math.max(
    1,
    ((iconSize * pixelRatio).round() * scale).toInt(),
  );
  late final double _stroke = (strokeWidth * scale * pixelRatio)
      .roundToDouble();
  late final double _outline = math.max(
    2.0,
    (scale * pixelRatio).roundToDouble(),
  );
  late final _type = label == null
      ? null
      : LabelTypesetter(
          text: label!,
          textSizePx: labelTextSize * pixelRatio,
          outlinePx: _outline,
          vertical: IconLabelLayout.isVertical(labelWritingMode),
          typeface: labelTypeFace,
          color: labelTextColor,
          stroke: labelStrokeColor,
        );
  late final _metrics = _type?.measure();
  late final _padding = math.max(0.0, _stroke / 2 - .75);
  late final _s = math.min(
    (size - 2 * _padding) / 23.5,
    (size - _padding) / 25.6,
  );
  late final _x = (size - 23.5 * _s) / 2;
  late final _y = (size - 25.6 * _s + strokeWidth * _s) / 2;
  late final layout = IconLabelLayout.compute(
    markerSize: size,
    bodyLeft: square ? 0 : _x + 4 * _s,
    bodyRight: square ? size.toDouble() : _x + 20 * _s,
    bodyTop: square ? 0 : _y,
    bodyBottom: square ? size.toDouble() : _y + 24 * _s,
    centerY: size * (square ? .5 : .35),
    sideCenterY: square ? size / 2 : _y + 12 * _s,
    label: _metrics,
    outlinePx: _outline,
    labelPosition: labelPosition,
  );
  @override
  Offset get anchor => layout.toBitmapFraction(requestedAnchor);
  @override
  Offset get infoAnchor => layout.toBitmapFraction(requestedInfoAnchor);
  @override
  Size get extentRatio => layout.extentRatio;
  Object getUniqueProperties() => fillColor;

  /// Kotlin `BaseIconProperties`: the appearance shared by every default
  /// icon, plus the image source this port keeps in the base class.
  Object get baseProperties => (
    strokeColor: strokeColor,
    strokeWidth: strokeWidth,
    scale: scale,
    label: label,
    labelTextColor: labelTextColor,
    labelTextSize: labelTextSize,
    labelTypeFace: labelTypeFace,
    labelStrokeColor: labelStrokeColor,
    infoAnchor: requestedInfoAnchor,
    iconSize: iconSize,
    debug: debug,
    labelPosition: labelPosition,
    labelWritingMode: labelWritingMode,
    anchor: requestedAnchor,
    square: square,
    asset: asset,
    image: image == null ? null : _contentHash(image!),
    imageUrl: imageUrl,
    remoteReady: _remote != null,
    pixelRatio: pixelRatio,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    other as AbstractDefaultIcon;
    return baseProperties == other.baseProperties &&
        getUniqueProperties() == other.getUniqueProperties();
  }

  @override
  int get hashCode =>
      baseProperties.hashCode * 31 + getUniqueProperties().hashCode;

  @override
  String toString() =>
      '$runtimeType(baseProperties=$baseProperties, '
      'uniqueProperties=${getUniqueProperties()})';
  void drawMarkerFill(
    ui.Canvas canvas,
    ui.Path path,
    double canvasSize,
    double iconScale,
  ) {
    canvas.drawColor(fillColor, ui.BlendMode.srcOver);
  }

  Object get _bodyKey => (
    runtimeType,
    getUniqueProperties(),
    strokeColor,
    strokeWidth,
    scale,
    iconSize,
    debug,
    square,
    asset,
    _remote ?? image,
    requestedAnchor,
    pixelRatio,
  );
  late final _labelKey = (
    label,
    labelTextColor,
    labelTextSize,
    labelTypeFace,
    labelStrokeColor,
    labelWritingMode,
    _outline,
    pixelRatio,
  );
  BitmapIcon? _bitmap, _body;
  MarkerTileLabel? _tileLabel;
  late final _empty = BitmapIcon(
    bitmap: transparentTilePng,
    anchor: anchor,
    size: Size(layout.bitmapWidth / pixelRatio, layout.bitmapHeight / pixelRatio),
  );
  @override
  BitmapIcon toBitmapIcon() => _bitmap ?? _empty;
  @override
  ({BitmapIcon body, MarkerTileLabel? label}) tileParts() =>
      (body: _body ?? _empty, label: _tileLabel);
  @override
  bool whenImageLoaded(void Function() listener) {
    final download = _download;
    if (download != null) {
      download.then((loaded) {
        if (loaded) listener();
      });
      return true;
    }
    if (_bitmap != null) return false;
    ready.then<void>(
      (_) => listener(),
      onError: (Object _, StackTrace __) {},
    );
    return true;
  }

  @override
  Future<BitmapIcon> rasterize(
    int w,
    int h,
    Offset anchor,
    void Function(ui.Canvas) draw,
  ) async {
    final recorder = ui.PictureRecorder();
    draw(ui.Canvas(recorder));
    final picture = recorder.endRecording();
    final bitmap = await picture.toImage(w, h);
    picture.dispose();
    final data = await bitmap.toByteData(format: ui.ImageByteFormat.png);
    bitmap.dispose();
    return BitmapIcon(
      bitmap: data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      anchor: anchor,
      size: Size(w / pixelRatio, h / pixelRatio),
    );
  }

  Future<ui.Image?> _loadSource() async {
    final data = asset == null ? null : await rootBundle.load(asset!);
    final bytes = data == null
        ? _remote ?? image
        : data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    return bytes == null ? null : await _decode(bytes);
  }

  Future<BitmapIcon> _renderBody(ui.Image? source) => rasterize(
    size,
    size,
    requestedAnchor,
    (canvas) => _drawBody(canvas, source),
  );

  Future<AbstractDefaultIcon> _render() async {
    final l = layout;
    final body = await BitmapIconCache.getOrCreate(_bodyKey, () async {
      final source = await _loadSource();
      try {
        return await _renderBody(source);
      } finally {
        source?.dispose();
      }
    });
    if (_type == null) {
      _body = _bitmap = body;
      return this;
    }
    final metrics = _metrics!;
    final labelBitmap = await BitmapIconCache.getOrCreate(_labelKey, () {
      final w = metrics.width.ceil(), h = metrics.height.ceil();
      return rasterize(
        w,
        h,
        _center,
        (canvas) => _type.draw(canvas, w / 2, h / 2, alignToPixel: true),
      );
    });
    final full = await BitmapIconCache.getOrCreate(
      (_bodyKey, _labelKey, labelPosition),
      () async {
        final source = square
            ? await _decode(body.bitmap)
            : await _loadSource();
        try {
          return await rasterize(l.bitmapWidth, l.bitmapHeight, anchor, (
            canvas,
          ) {
            if (debug && !square)
              drawDebugFrame(canvas, l.bitmapWidth, l.bitmapHeight);
            canvas.save();
            canvas.translate(l.markerOffsetX, l.markerOffsetY);
            if (square) {
              canvas.drawImage(source!, ui.Offset.zero, ui.Paint());
            } else {
              _drawBody(canvas, source, drawDebug: false);
            }
            canvas.restore();
            _type.draw(canvas, l.labelCenterX, l.labelCenterY);
          });
        } finally {
          source?.dispose();
        }
      },
    );
    _body = body;
    _tileLabel = MarkerTileLabel(
      labelBitmap,
      centerOffsetX:
          (l.labelCenterX - l.markerOffsetX - requestedAnchor.dx * size) /
          pixelRatio,
      centerOffsetY:
          (l.labelCenterY - l.markerOffsetY - requestedAnchor.dy * size) /
          pixelRatio,
    );
    LabelledIconExtent.note(
      width: full.size.width,
      height: full.size.height,
      anchorX: full.anchor.dx,
      anchorY: full.anchor.dy,
    );
    _bitmap = full;
    return this;
  }

  Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  @override
  void drawDebugFrame(ui.Canvas canvas, int w, int h) => canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _black,
  );
  void _drawBody(ui.Canvas canvas, ui.Image? source, {bool drawDebug = true}) {
    final path = _pinPath();
    canvas.save();
    if (!square) canvas.clipPath(path);
    if (source != null) {
      final w = source.width.toDouble(),
          h = source.height.toDouble(),
          side = math.min(w, h);
      final src = square
          ? ui.Rect.fromLTWH(0, 0, w, h)
          : ui.Rect.fromLTWH((w - side) / 2, (h - side) / 2, side, side);
      canvas.drawImageRect(
        source,
        src,
        ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.high,
      );
    } else if (!square) {
      drawMarkerFill(canvas, path, size.toDouble(), _s);
    }
    canvas.restore();
    if (!square)
      canvas.drawPath(
        path,
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeJoin = ui.StrokeJoin.round
          ..strokeCap = ui.StrokeCap.round
          ..strokeWidth = _stroke
          ..color = strokeColor,
      );
    if (debug && drawDebug) drawDebugFrame(canvas, size, size);
  }

  static ui.Path markerPath() => ui.Path()
    ..moveTo(12, 0)
    ..relativeCubicTo(-4.4183, 0, -8, 3.5817, -8, 8)
    ..relativeCubicTo(0, 1.421, .3816, 2.75, 1.0312, 3.906)
    ..relativeCubicTo(.1079, .192, .221, .381, .3438, .563)
    ..relativeLineTo(6.625, 11.531)
    ..relativeLineTo(6.625, -11.531)
    ..relativeCubicTo(.102, -.151, .19, -.311, .281, -.469)
    ..relativeLineTo(.063, -.094)
    ..relativeCubicTo(.649, -1.156, 1.031, -2.485, 1.031, -3.906)
    ..relativeCubicTo(0, -4.4183, -3.582, -8, -8, -8)
    ..close();

  ui.Path _pinPath() {
    final path = markerPath();
    return path.transform(
      Float64List.fromList([
        _s,
        0,
        0,
        0,
        0,
        _s,
        0,
        0,
        0,
        0,
        1,
        0,
        _x,
        _y,
        0,
        1,
      ]),
    );
  }
}

final _contentHashes = Expando<int>('MarkerIconContentHash');

/// The content hash of [bytes], computed once per list.
int _contentHash(Uint8List bytes) =>
    _contentHashes[bytes] ??= Object.hashAll(bytes);
