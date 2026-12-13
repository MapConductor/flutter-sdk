import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

/// Screen = 1000 px per degree around (35, 139), y down.
class FakeHolder extends MapViewHolderInterface<Object, Object> {
  @override
  final map = Object();
  @override
  final mapView = Object();
  @override
  Offset? toScreenOffset(GeoPointInterface position) => Offset(
    (position.longitude - 139) * 1000,
    (35 - position.latitude) * 1000,
  );
  @override
  GeoPoint? fromScreenOffsetSync(Offset offset) =>
      GeoPoint.fromLatLong(35 - offset.dy / 1000, 139 + offset.dx / 1000);
}

class FakeMap extends BaseMapViewController {
  @override
  final FakeHolder holder = FakeHolder();
  @override
  void moveCamera(MapCameraPosition position) {}
  @override
  void animateCamera(MapCameraPosition position, int duration) {}
  @override
  void fitBounds(GeoRectBounds bounds, int padding) {}
  @override
  bool dispatchMarkerTap(GeoPointInterface position) =>
      dispatchGeoMarkerClick(position);
}

class SolidIcon implements MarkerIconInterface {
  const SolidIcon();
  @override
  Offset get anchor => const Offset(0.5, 0.5);
  @override
  Offset get infoAnchor => const Offset(0.5, 0);
  @override
  double get iconSize => 48;
  @override
  double get scale => 1;
  @override
  bool get debug => false;
  @override
  BitmapIcon toBitmapIcon() => BitmapIcon(
    bitmap: Uint8List(32),
    anchor: anchor,
    size: const Size(20, 20),
  );
}

/// Draws into a map of id -> position; actual markers are ids.
class FakeRenderer extends MarkerOverlayRendererInterface<String> {
  FakeRenderer(this.holder);
  @override
  final FakeHolder holder;
  final drawn = <String, GeoPointInterface>{};
  int posts = 0;

  @override
  List<String?> onAdd(
    List<MarkerOverlayRendererInterfaceAddParamsInterface> data,
  ) {
    for (final item in data) {
      drawn[item.state.id] = item.state.position;
    }
    return [for (final item in data) item.state.id];
  }

  @override
  List<String?> onChange(
    List<MarkerOverlayRendererInterfaceChangeParamsInterface<String>> data,
  ) {
    for (final item in data) {
      drawn[item.current.state.id] = item.current.state.position;
    }
    return [for (final item in data) item.current.state.id];
  }

  @override
  void onRemove(List<MarkerEntityInterface<String>> data) {
    for (final entity in data) {
      drawn.remove(entity.state.id);
    }
  }

  @override
  void onAnimate(MarkerEntityInterface<String> entity) {}
  @override
  void onPostProcess() => posts++;
}

class FakeSupport extends MarkerRenderingSupport<String> {
  FakeSupport(this.map);
  final FakeMap map;
  final renderers = <FakeRenderer>[];
  final registered = <MarkerEventControllerInterface<String>>[];
  int ready = 0;

  @override
  MarkerOverlayRendererInterface<String> createMarkerRenderer(
    MarkerRenderingStrategyInterface<String> strategy,
  ) {
    final renderer = FakeRenderer(map.holder);
    renderers.add(renderer);
    return renderer;
  }

  @override
  MarkerEventControllerInterface<String> createMarkerEventController(
    StrategyMarkerController<String> controller,
    MarkerOverlayRendererInterface<String> renderer,
  ) => DefaultMarkerEventController(controller);

  @override
  void registerMarkerEventController(
    MarkerEventControllerInterface<String> controller,
  ) => registered.add(controller);

  @override
  void unregisterMarkerEventController(
    MarkerEventControllerInterface<String> controller,
  ) => registered.remove(controller);

  @override
  void onMarkerRenderingReady() => ready++;
}

MapCameraPosition camera(
  double zoom, {
  double lat = 35.0,
  double lng = 139.0,
  double span = 0.05,
}) => MapCameraPosition(
  position: GeoPoint.fromLatLong(lat, lng),
  zoom: zoom,
  visibleRegion: VisibleRegion(
    bounds: GeoRectBounds(
      southWest: GeoPoint.fromLatLong(lat - span, lng - span),
      northEast: GeoPoint.fromLatLong(lat + span, lng + span),
    ),
  ),
);

/// Five markers 140 m apart from (35, 139) and one far away.
List<MarkerState> sampleMarkers() => [
  for (var i = 0; i < 5; i++)
    MarkerState(
      id: 'near$i',
      position: GeoPoint.fromLatLong(35 + i * 1e-3, 139 + i * 1e-3),
      icon: const SolidIcon(),
    ),
  MarkerState(
    id: 'far',
    position: const GeoPoint.fromLatLong(35.04, 139.04),
    icon: const SolidIcon(),
  ),
];
