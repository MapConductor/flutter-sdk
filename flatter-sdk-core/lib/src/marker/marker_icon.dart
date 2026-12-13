import 'dart:ui' as ui;
import 'dart:ui' show Offset;
import 'marker.dart';

abstract interface class MarkerIconInterface {
  double get scale;
  Offset get anchor;
  double get iconSize;
  Offset get infoAnchor;
  bool get debug;

  BitmapIcon toBitmapIcon();
}

/// Implemented by icons whose initial image may arrive asynchronously.
abstract interface class ImageLoadingMarkerIcon implements MarkerIconInterface {
  /// Calls [listener] once when the image arrives (failure included).
  /// Returns false without calling it when there is nothing to wait for.
  bool whenImageLoaded(void Function() listener);
}

/// Local rasterization finishes before remote image loading, if any.
abstract interface class RasterizedMarkerIcon
    implements ImageLoadingMarkerIcon {
  Future<MarkerIconInterface> get ready;
}

abstract class AbstractMarkerIcon implements MarkerIconInterface {
  void drawDebugFrame(ui.Canvas canvas, int width, int height);
  Future<BitmapIcon> rasterize(
      int width, int height, Offset anchor, void Function(ui.Canvas) draw);
}

/// The drawable path shared by image icons. The host decodes the image and
/// owns its lifetime. The label is composed only after the body is ready.
mixin AndroidDrawableIcon on AbstractMarkerIcon {
  void drawDrawable(ui.Canvas canvas, ui.Image drawable, int width, int height);

  Future<BitmapIcon> toBitmap(ui.Image? drawable, int width, int height,
          {required Offset anchor}) =>
      rasterize(width, height, anchor, (canvas) {
        if (drawable != null) drawDrawable(canvas, drawable, width, height);
        if (debug) drawDebugFrame(canvas, width, height);
      });
}
