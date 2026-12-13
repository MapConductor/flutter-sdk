import '../controller/overlay_controller_interface.dart';
import '../controller/overlay_kind.dart';
import '../controller/overlay_hit_resolver.dart';
import '../map/map_capability.dart';
import '../map/map_service_registry.dart';
import 'dart:ui' show Offset;
import '../features/geo_point.dart';
import '../zoom/abstract_zoom_altitude_converter.dart';
import '../zoom/web_mercator_zoom_altitude_converter.dart';

class ViolationException extends AssertionError {
  ViolationException(String message) : super(message);
}

/// Runtime checks shared by map drivers. These stay active in release builds.
abstract final class MapDriverConformance {
  static void checkZoomConverter(WebMercatorZoomAltitudeConverter converter,
      {List<double> latitudes = const [0, 35, 60, 85, -85],
      List<double> zooms = const [0, 1, 5.5, 10, 15.25, 22]}) {
    const min = AbstractZoomAltitudeConverter.MIN_ZOOM_LEVEL,
        max = AbstractZoomAltitudeConverter.MAX_ZOOM_LEVEL;
    for (final latitude in latitudes) {
      for (final zoom in zooms) {
        final native = converter.toNativeZoom(zoom, latitude: latitude);
        final roundTrip = converter.toUnifiedZoom(native, latitude: latitude);
        if (native > min &&
            native < max &&
            !((roundTrip - zoom.clamp(min, max)).abs() < 1e-6))
          throw ViolationException(
              'Zoom round-trip failed at $latitude: $zoom -> $native -> $roundTrip');
      }
      double previous = double.negativeInfinity;
      for (int step = 0; step <= 22; step++) {
        final native =
            converter.toNativeZoom(step.toDouble(), latitude: latitude);
        if (!(native >= previous))
          throw ViolationException(
              'Non-monotonic zoom at $latitude, step $step');
        previous = native;
      }
    }
    for (final extreme in [-100.0, 1000.0]) {
      final zoom = converter.toUnifiedZoom(extreme);
      if (!(zoom >= min && zoom <= max))
        throw ViolationException('Zoom out of range: $zoom');
    }
  }

  static void checkOverlaySlots(List<Object> controllers,
      {Set<OverlayKind> expected = const {
        OverlayKind.Marker,
        OverlayKind.Circle,
        OverlayKind.GroundImage,
        OverlayKind.Polyline,
        OverlayKind.Polygon,
        OverlayKind.RasterLayer,
      }}) {
    final kinds = controllers
        .whereType<SlottedOverlayController<Object?, Object?>>()
        .map((c) => c.kind)
        .toSet();
    final missing = expected.difference(kinds);
    if (missing.isNotEmpty)
      throw ViolationException('Missing overlay slots: $missing');
  }

  static void checkCascadeOrder(
      [List<OverlayKind> order = OverlayHitResolver.CANONICAL_ORDER]) {
    if (order.contains(OverlayKind.Marker))
      throw ViolationException('Marker taps require screen projection');
    final circle = order.indexOf(OverlayKind.Circle),
        polygon = order.indexOf(OverlayKind.Polygon);
    if (polygon >= 0 && (circle < 0 || circle >= polygon))
      throw ViolationException('Circle must precede polygon: $order');
  }

  static void checkCapabilityDeclarations(MapServiceRegistry registry) {
    for (final capability in MapCapability.values) {
      final status = registry.capabilityStatus(capability);
      if (status.isKnownUnsupported && (status.reason ?? '').trim().isEmpty)
        throw ViolationException(
            '$capability has no reason for being unsupported');
    }
  }

  static void checkProjectionRoundTrip(
      {required Offset? Function(GeoPointInterface) toScreen,
      required GeoPointInterface? Function(Offset) fromScreen,
      required Iterable<GeoPointInterface> samples}) {
    for (final point in samples) {
      final screen = toScreen(point);
      if (screen == null) continue;
      final back = fromScreen(screen);
      if (back == null ||
          !((back.latitude - point.latitude).abs() < 1e-5 &&
              (back.longitude - point.longitude).abs() < 1e-5))
        throw ViolationException(
            'Projection round-trip failed: $point -> $screen -> $back');
    }
  }
}
