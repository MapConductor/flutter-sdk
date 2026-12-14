import 'dart:async';
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform, visibleForTesting;
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

/// The imperative map object android-sdk calls `GoogleMap`
/// (`com.google.android.gms.maps.GoogleMap`): what `GoogleMapViewHolder.map`
/// holds.
///
/// google_maps_flutter's own `GoogleMap` widget owns the map's objects as
/// widget parameters and throws for events of objects it did not create, so
/// MapConductor drives the plugin's platform interface directly, as the
/// widget does: one map id, its configuration, its objects and its events.
/// Objects are immutable values; [markers] and the other stores keep the last
/// value sent per id and send what changed in one platform call per batch.
class GoogleMapPlatformMap {
  GoogleMapPlatformMap(
    this.mapId, {
    required gm.CameraPosition initialCameraPosition,
    required gm.MapConfiguration configuration,
    double devicePixelRatio = 1,
  }) : cameraPosition = initialCameraPosition,
       _configuration = configuration,
       screenScale = screenScaleFor(devicePixelRatio) {
    _cameraMoves = _platform
        .onCameraMove(mapId: mapId)
        .listen((event) => cameraPosition = event.value);
  }

  final int mapId;

  /// The camera the map shows, as of its last camera event. Android reads
  /// `GoogleMap.cameraPosition` synchronously; the plugin reports it with
  /// each camera move.
  gm.CameraPosition cameraPosition;

  gm.MapConfiguration _configuration;
  late final StreamSubscription<gm.CameraMoveEvent> _cameraMoves;
  bool _disposed = false;

  gm.GoogleMapsFlutterPlatform get _platform =>
      gm.GoogleMapsFlutterPlatform.instance;

  /// Plugin screen coordinates per logical pixel. google_maps_flutter_android
  /// reports and takes physical pixels (`Projection.toScreenLocation`);
  /// iOS and the web use logical points.
  final double screenScale;

  @visibleForTesting
  static double screenScaleFor(double devicePixelRatio) =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? devicePixelRatio
      : 1;

  bool get isDisposed => _disposed;

  late final markers = GoogleMapObjectStore<gm.Marker>(
    (previous, current) => _platform.updateMarkers(
      gm.MarkerUpdates.from(previous, current),
      mapId: mapId,
    ),
    isDisposed: () => _disposed,
  );
  late final polygons = GoogleMapObjectStore<gm.Polygon>(
    (previous, current) => _platform.updatePolygons(
      gm.PolygonUpdates.from(previous, current),
      mapId: mapId,
    ),
    isDisposed: () => _disposed,
  );
  late final polylines = GoogleMapObjectStore<gm.Polyline>(
    (previous, current) => _platform.updatePolylines(
      gm.PolylineUpdates.from(previous, current),
      mapId: mapId,
    ),
    isDisposed: () => _disposed,
  );
  late final groundOverlays = GoogleMapObjectStore<gm.GroundOverlay>(
    (previous, current) => _platform.updateGroundOverlays(
      gm.GroundOverlayUpdates.from(previous, current),
      mapId: mapId,
    ),
    isDisposed: () => _disposed,
  );

  /// Tile overlays go to the plugin as a whole set; it diffs them itself.
  final _tileOverlays = <gm.TileOverlayId, gm.TileOverlay>{};
  Future<void> _tileTail = Future.value();

  Future<void> addTileOverlay(gm.TileOverlay overlay) {
    _tileOverlays[overlay.tileOverlayId] = overlay;
    return _sendTileOverlays();
  }

  Future<void> removeTileOverlay(gm.TileOverlayId id) {
    if (_tileOverlays.remove(id) == null) return _tileTail;
    return _sendTileOverlays();
  }

  Iterable<gm.TileOverlay> get tileOverlays => _tileOverlays.values;

  Future<void> _sendTileOverlays() {
    final set = _tileOverlays.values.toSet();
    return _tileTail = _tileTail.then((_) async {
      if (_disposed) return;
      try {
        await _platform.updateTileOverlays(newTileOverlays: set, mapId: mapId);
      } catch (_) {
        // The map went away.
      }
    });
  }

  Future<void> clearTileCache(gm.TileOverlayId id) async {
    if (_disposed || !_tileOverlays.containsKey(id)) return;
    try {
      await _platform.clearTileCache(id, mapId: mapId);
    } catch (_) {}
  }

  gm.MapConfiguration get configuration => _configuration;

  /// Sends what differs from the current configuration (Android's
  /// `GoogleMap.mapType = ...`, `uiSettings`, camera target bounds and zoom
  /// preferences are configuration entries of the plugin).
  Future<void> updateConfiguration(gm.MapConfiguration next) async {
    final diff = next.diffFrom(_configuration);
    if (diff.isEmpty || _disposed) return;
    _configuration = next;
    try {
      await _platform.updateMapConfiguration(diff, mapId: mapId);
    } catch (_) {}
  }

  gm.MapType get mapType => _configuration.mapType ?? gm.MapType.normal;

  Future<void> setMapType(gm.MapType value) =>
      updateConfiguration(_copy(mapType: value));

  Future<void> setGestures({
    required bool scroll,
    required bool zoom,
    required bool rotate,
    required bool tilt,
  }) => updateConfiguration(
    _copy(
      scrollGesturesEnabled: scroll,
      zoomGesturesEnabled: zoom,
      rotateGesturesEnabled: rotate,
      tiltGesturesEnabled: tilt,
    ),
  );

  /// Android's `setLatLngBoundsForCameraTarget`.
  Future<void> setLatLngBoundsForCameraTarget(gm.LatLngBounds? bounds) =>
      updateConfiguration(
        _copy(cameraTargetBounds: gm.CameraTargetBounds(bounds)),
      );

  /// Android's `resetMinMaxZoomPreference` + `setMin/MaxZoomPreference`.
  Future<void> setMinMaxZoomPreference(double? min, double? max) =>
      updateConfiguration(
        _copy(minMaxZoomPreference: gm.MinMaxZoomPreference(min, max)),
      );

  gm.MapConfiguration _copy({
    gm.MapType? mapType,
    bool? scrollGesturesEnabled,
    bool? zoomGesturesEnabled,
    bool? rotateGesturesEnabled,
    bool? tiltGesturesEnabled,
    gm.CameraTargetBounds? cameraTargetBounds,
    gm.MinMaxZoomPreference? minMaxZoomPreference,
  }) => _configuration.applyDiff(
    gm.MapConfiguration(
      mapType: mapType,
      scrollGesturesEnabled: scrollGesturesEnabled,
      zoomGesturesEnabled: zoomGesturesEnabled,
      rotateGesturesEnabled: rotateGesturesEnabled,
      tiltGesturesEnabled: tiltGesturesEnabled,
      cameraTargetBounds: cameraTargetBounds,
      minMaxZoomPreference: minMaxZoomPreference,
    ),
  );

  Future<void> moveCamera(gm.CameraUpdate update) =>
      _platform.moveCamera(update, mapId: mapId);

  Future<void> animateCamera(gm.CameraUpdate update, {Duration? duration}) =>
      _platform.animateCameraWithConfiguration(
        update,
        gm.CameraUpdateAnimationConfiguration(duration: duration),
        mapId: mapId,
      );

  Future<gm.LatLngBounds> getVisibleRegion() =>
      _platform.getVisibleRegion(mapId: mapId);

  /// Re-reads the camera's target and zoom from the map. The plugin has no
  /// camera getter and reports the camera only with move events, which iOS
  /// does not send for every programmatic move; the target is the point under
  /// the centre of [viewSize] (logical pixels), bearing and tilt stay those
  /// of the last event.
  Future<void> refreshCameraPosition(Size viewSize) async {
    if (_disposed || viewSize.width <= 0 || viewSize.height <= 0) return;
    try {
      final camera = cameraPosition;
      final center = Offset(viewSize.width / 2, viewSize.height / 2);
      final results = await Future.wait<Object>([
        toScreenLocation(camera.target),
        _platform.getZoomLevel(mapId: mapId),
      ]);
      // The event's target is exact; the screen centre is read back in whole
      // pixels, so it replaces the target only when the camera has moved.
      final stale = ((results[0] as Offset) - center).distance > 2;
      cameraPosition = gm.CameraPosition(
        target: stale ? await fromScreenLocation(center) : camera.target,
        zoom: results[1] as double,
        bearing: camera.bearing,
        tilt: camera.tilt,
      );
    } catch (_) {}
  }

  /// Whether the map reports a visible region with an extent (it reports
  /// an empty one until it has drawn).
  Future<bool> hasVisibleRegion() async {
    try {
      final bounds = await getVisibleRegion();
      return bounds.northeast.latitude != bounds.southwest.latitude &&
          bounds.northeast.longitude != bounds.southwest.longitude;
    } catch (_) {
      return false;
    }
  }

  /// Android's `projection.toScreenLocation`, in logical pixels.
  Future<Offset> toScreenLocation(gm.LatLng position) async {
    final point = await _platform.getScreenCoordinate(position, mapId: mapId);
    return Offset(point.x / screenScale, point.y / screenScale);
  }

  /// Android's `projection.fromScreenLocation`, from logical pixels.
  Future<gm.LatLng> fromScreenLocation(Offset offset) => _platform.getLatLng(
    gm.ScreenCoordinate(
      x: (offset.dx * screenScale).round(),
      y: (offset.dy * screenScale).round(),
    ),
    mapId: mapId,
  );

  Stream<gm.CameraMoveStartedEvent> get onCameraMoveStarted =>
      _platform.onCameraMoveStarted(mapId: mapId);
  Stream<gm.CameraMoveEvent> get onCameraMove =>
      _platform.onCameraMove(mapId: mapId);
  Stream<gm.CameraIdleEvent> get onCameraIdle =>
      _platform.onCameraIdle(mapId: mapId);
  Stream<gm.MapTapEvent> get onTap => _platform.onTap(mapId: mapId);
  Stream<gm.MapLongPressEvent> get onLongPress =>
      _platform.onLongPress(mapId: mapId);
  Stream<gm.MarkerTapEvent> get onMarkerTap =>
      _platform.onMarkerTap(mapId: mapId);
  Stream<gm.MarkerDragStartEvent> get onMarkerDragStart =>
      _platform.onMarkerDragStart(mapId: mapId);
  Stream<gm.MarkerDragEvent> get onMarkerDrag =>
      _platform.onMarkerDrag(mapId: mapId);
  Stream<gm.MarkerDragEndEvent> get onMarkerDragEnd =>
      _platform.onMarkerDragEnd(mapId: mapId);

  /// The objects the map has (or gets with the next flush) as `kind:id`:
  /// for tests and diagnostics.
  List<String> debugIds() => [
    for (final id in markers.ids) 'marker:${id.value}',
    for (final id in polygons.ids) 'polygon:${id.value}',
    for (final id in polylines.ids) 'polyline:${id.value}',
    for (final id in groundOverlays.ids) 'ground:${id.value}',
    for (final id in _tileOverlays.keys) 'tile:${id.value}',
  ];

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_cameraMoves.cancel());
    _platform.dispose(mapId: mapId);
  }
}

/// The last value sent per id of one kind of map object, with the changes
/// waiting to be sent. Changes made in the same microtask go out in one
/// platform call; [flush] sends them at once.
class GoogleMapObjectStore<T extends gm.MapsObject<T>> {
  GoogleMapObjectStore(this._send, {required bool Function() isDisposed})
    : _isDisposed = isDisposed;

  final Future<void> Function(Set<T> previous, Set<T> current) _send;
  final bool Function() _isDisposed;
  final _current = <gm.MapsObjectId<T>, T>{};
  final _pending = <gm.MapsObjectId<T>, T?>{};
  bool _scheduled = false;
  Future<void> _tail = Future.value();

  /// The value the map shows (or will show after the next flush).
  T? operator [](gm.MapsObjectId<T> id) =>
      _pending.containsKey(id) ? _pending[id] : _current[id];

  /// The ids the map shows (or will show after the next flush).
  Iterable<gm.MapsObjectId<T>> get ids =>
      {..._current.keys, ..._pending.keys}.where((id) => this[id] != null);

  int get length => ids.length;

  void put(T value) {
    _pending[value.mapsId] = value;
    _schedule();
  }

  void remove(gm.MapsObjectId<T> id) {
    _pending[id] = null;
    _schedule();
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    scheduleMicrotask(() => unawaited(flush()));
  }

  /// Sends the waiting changes. Completes when the map has them.
  Future<void> flush() {
    _scheduled = false;
    if (_pending.isEmpty) return _tail;
    final previous = <T>{}, current = <T>{};
    for (final MapEntry(key: id, value: value) in _pending.entries) {
      final old = _current[id];
      if (old != null) previous.add(old);
      if (value != null) {
        current.add(value);
        _current[id] = value;
      } else {
        _current.remove(id);
      }
    }
    _pending.clear();
    return _tail = _tail.then((_) async {
      if (_isDisposed()) return;
      try {
        await _send(previous, current);
      } catch (_) {
        // The map went away.
      }
    });
  }
}
