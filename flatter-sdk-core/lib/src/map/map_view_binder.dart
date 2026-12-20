import 'dart:async';

import '../circle/circle.dart';
import '../circle/sync_circle_state.dart';
import '../controller/base_map_view_controller.dart';
import '../controller/overlay_kind.dart';
import '../info/info_bubble_entry.dart';
import '../internal_map_conductor_api.dart';
import '../marker/marker.dart';
import '../marker/marker_animation_overlay.dart';
import '../marker/marker_rendering_support.dart';
import '../marker/sync_marker_state.dart';
import '../overlay_collector.dart';
import '../owned_overlays.dart';
import '../polygon/polygon.dart';
import '../polygon/sync_polygon_state.dart';
import '../polyline/polyline.dart';
import '../polyline/sync_polyline_state.dart';
import 'add_progress_host.dart';
import 'camera_restriction.dart';
import 'map_service_registry.dart';
import 'map_ui_settings.dart';
import 'map_view_scope.dart';
import 'map_view_state.dart';
import 'vector_style_mutation_support.dart';
import 'vector_style_support.dart';

/// What a map view does with its controller, without any UI: every
/// provider's map view calls this instead of wiring the controller itself.
/// The Flutter counterpart of android-sdk-core's `MapViewBinder`;
/// ios-sdk-core and js-sdk-core have the same class (MapConductor/parity
/// manifest).
///
/// The map view still decides *when* (the style is loaded, the view leaves);
/// this decides *what*. It holds no map state: what it needs from one is
/// passed in.
///
/// Flutter runs a map's `content` on every rebuild, as SwiftUI does on iOS, so
/// this also has [applyContent] (iOS's `apply(content)`): what a run declares
/// goes through [OwnedOverlays] (an id keeps its first object, which takes
/// the new values) into [MapViewScope]'s collectors. The collectors then
/// render through [registry] and send in-place changes to the controller, as
/// on android.
@InternalMapConductorApi()
class MapViewBinder {
  MapViewBinder(
    this.scope, {
    MapOverlayRegistry? registry,
    this.markers = true,
    this.onError,
  }) : registry = registry ?? scope.buildRegistry() {
    for (final overlay in this.registry.getAll()) {
      _untouched[overlay] = overlay.flow.value;
    }
  }

  /// Where a render that throws is reported (the view's `onError`). Without
  /// it the error goes to the zone, as an uncaught async error.
  final void Function(Object error, StackTrace stack)? onError;

  final MapViewScope scope;

  /// What the collectors render through. Fixed for the life of the view.
  final MapOverlayRegistry registry;

  /// false when the host hands markers to the controller itself: marker
  /// updates are not routed and no marker animation host is set.
  final bool markers;

  final _markers = OwnedOverlays<MarkerState>(syncMarkerState);
  final _circles = OwnedOverlays<CircleState>(syncCircleState);
  final _polylines = OwnedOverlays<PolylineState>(syncPolylineState);
  final _polygons = OwnedOverlays<PolygonState>(syncPolygonState);
  final _handed = <Object, List<ComponentState>>{};

  /// What each [OwnedOverlays] last gave for the map.
  final _ownedOut = <Object, List<ComponentState>>{};

  BaseMapViewController? _bound;

  /// What shows the bubbles, while bound.
  InfoBubbleHost? _infoBubbleHost;

  /// Each overlay's value before any content declared its kind. That value
  /// is not rendered: a kind the content has never declared is left to the
  /// app (a page that calls `compositionMarkers` itself and declares only
  /// its bubbles in `content`), and an empty render would take the app's
  /// overlays off. Once declared, the content owns the kind: declaring none
  /// of it again takes it off.
  final _untouched = <MapOverlayInterface<ComponentState>, Object>{};

  /// The value each overlay last rendered, across binds. Binding again
  /// after a style reload does not render it again: the controller restores
  /// what it had, and rendering what the collectors held would take off
  /// overlays the app added to the controller itself.
  final _lastRendered = <MapOverlayInterface<ComponentState>, Object>{};
  final _renderers = <_OverlayRenderer>[];

  /// Runs [declare] (one run of the view's `content` against [scope]) and
  /// hands what it declared to the collectors. While bound, completes once
  /// that has been rendered (as a map view's composition did before the
  /// binder: `onMapReady` sees the content on the map). [host] keeps the
  /// contributions' effects across runs; it receives this run's
  /// contributions first, so that what the effects show is part of it.
  ///
  /// An id keeps the object that first brought it ([OwnedOverlays]). Ground
  /// images and raster layers have no bulk form; the object declared now is
  /// the one on the map, as on android.
  Future<void> applyContent(void Function() declare,
      {MapContentHost? host}) async {
    final declared = scope.declared..clear();
    declare();
    if (host != null) {
      final contributions = List.of(declared.contributions);
      await host.reconcile(contributions);
      host.emit(scope);
    }
    final copied = <String>{};
    final markers = _owned(_markers, declared.markers, copied);
    final circles = _owned(_circles, declared.circles, copied);
    final polylines = _owned(_polylines, declared.polylines, copied);
    final polygons = _owned(_polygons, declared.polygons, copied);
    // Before the hand-over, so that no arrival comes ahead of it.
    _trackProgress(declared.addProgress, copied, {
      OverlayKind.Marker: markers.$1,
      OverlayKind.Circle: circles.$1,
      OverlayKind.Polyline: polylines.$1,
      OverlayKind.Polygon: polygons.$1,
    });
    _hand(scope.markerCollector, markers);
    _hand(scope.circleCollector, circles);
    _hand(scope.polylineCollector, polylines);
    _hand(scope.polygonCollector, polygons);
    _hand(scope.groundImageCollector, (List.of(declared.groundImages), false));
    _hand(scope.rasterLayerCollector, (List.of(declared.rasterLayers), false));
    _showInfoBubbles(declared.infoBubbles);
    declared.clear();
    await _rendered();
    // Markers this run added or moved: their bubbles are placed from them.
    _infoBubbleHost?.updateAllLayouts();
  }

  /// The content's bubbles: kept on the scope, shown by the bound host. A
  /// later bubble with the same id replaces an earlier one.
  void _showInfoBubbles(List<InfoBubbleEntry> declared) {
    final byId = <String, InfoBubbleEntry>{};
    for (final entry in declared) {
      byId.remove(entry.id);
      byId[entry.id] = entry;
    }
    final entries = List<InfoBubbleEntry>.unmodifiable(byId.values);
    if (entries.isEmpty && scope.infoBubbles.isEmpty) return;
    scope.infoBubbles = entries;
    _infoBubbleHost?.syncInfoBubbles(entries);
  }

  /// Completes when every renderer has rendered what it was offered so far.
  Future<void> _rendered() async {
    // The flows deliver to their listeners asynchronously.
    await Future<void>.delayed(Duration.zero);
    for (final renderer in List.of(_renderers)) {
      await renderer.idle;
    }
  }

  /// The list as it goes to the map, and whether values changed in objects
  /// already there (their ids are added to [copied]).
  (List<S>, bool) _owned<S extends ComponentState>(
      OwnedOverlays<S> owned, List<S> declared, Set<String> copied) {
    // The objects already on the map, in the same order: nothing to copy.
    // A rebuild declares them again; going through a list of hundreds of
    // thousands on every rebuild held the frame.
    final last = _ownedOut[owned];
    if (last != null && _sameObjects(last, declared)) {
      return (last as List<S>, false);
    }
    final change = owned.set(List.of(declared));
    _ownedOut[owned] = change.states;
    for (final state in change.copied) {
      copied.add(state.id);
    }
    return (change.states, change.copied.isNotEmpty);
  }

  /// Hands the scope's add-progress trackers this run's declarations, each
  /// state replaced by the object that goes to the map with its id (the one
  /// the map reports as added). A state the collectors do not get (a
  /// cluster group's) stays as declared.
  void _trackProgress(List<AddProgressRequest> requests, Set<String> copied,
      Map<OverlayKind, List<ComponentState>> handing) {
    if (requests.isEmpty && scope.addProgress.size == 0) return;
    final byKind = <OverlayKind, Map<String, ComponentState>>{};
    scope.addProgress.sync([
      for (final request in requests)
        AddProgressRequest(
          kind: request.kind,
          callbacks: request.callbacks,
          key: request.key,
          states: () {
            final handed = handing[request.kind];
            if (handed != null && _sameObjects(handed, request.states)) {
              return handed;
            }
            final owned = byKind[request.kind] ??= {
              for (final state in handing[request.kind] ?? const [])
                state.id: state,
            };
            return [
              for (final state in request.states) owned[state.id] ?? state,
            ];
          }(),
        ),
    ], copied: copied);
  }

  /// Hands [list] to [collector] unless it is the list handed last time,
  /// object for object, and no value was copied into those objects (the
  /// copies are silent: only a new hand-over makes the renderer look). An
  /// empty list for a kind the content has never declared is not handed
  /// ([_untouched]).
  void _hand<S extends ComponentState>(
      OverlayCollector<S> collector, (List<S>, bool) handing) {
    final (list, copied) = handing;
    final last = _handed[collector];
    if (last == null && list.isEmpty) return;
    if (!copied && last != null && _sameObjects(last, list)) return;
    _handed[collector] = list;
    collector.replaceAll(list);
  }

  static bool _sameObjects(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  /// The map's style is loaded and [controller] draws on it: render what the
  /// collectors hold now (the kinds a content has declared) and whenever it
  /// changes, send in-place state changes to the controller, show marker
  /// animations through [markerAnimations] (the scope's store unless given)
  /// and the content's bubbles through [infoBubbles], which also hears when
  /// a marker moves so that its bubble follows. Until [unbindOverlays].
  void bindOverlays(
    BaseMapViewController controller, {
    InfoBubbleHost? infoBubbles,
    MarkerAnimationOverlayHost? markerAnimations,
  }) {
    unbindOverlays();
    _bound = controller;
    _infoBubbleHost = infoBubbles;
    if (markers) {
      scope.markerCollector.setUpdateHandler((state) async {
        if (!controller.hasMarker(state)) return;
        await controller.updateMarker(state);
        // The bubble is placed from the marker's position, which this just
        // moved (android's Compose layer re-reads it when it recomposes;
        // js-sdk-core's `onMarkerUpdated`).
        _infoBubbleHost?.updateInfoBubblePosition(state.id);
      });
    }
    scope.circleCollector.setUpdateHandler((state) async {
      if (controller.hasCircle(state)) await controller.updateCircle(state);
    });
    scope.polylineCollector.setUpdateHandler((state) async {
      if (controller.hasPolyline(state)) await controller.updatePolyline(state);
    });
    scope.polygonCollector.setUpdateHandler((state) async {
      if (controller.hasPolygon(state)) await controller.updatePolygon(state);
    });
    scope.groundImageCollector.setUpdateHandler((state) async {
      if (controller.hasGroundImage(state)) {
        await controller.updateGroundImage(state);
      }
    });
    scope.rasterLayerCollector.setUpdateHandler((state) async {
      if (controller.hasRasterLayer(state)) {
        await controller.updateRasterLayer(state);
      }
    });
    if (markers) {
      controller.setMarkerAnimationOverlayHost(
          markerAnimations ?? scope.markerAnimations);
    }
    infoBubbles?.syncInfoBubbles(scope.infoBubbles);
    scope.addProgress.bind(controller);
    for (final overlay in registry.getAll()) {
      _renderers.add(
          _OverlayRenderer(overlay, controller, onError, _untouched[overlay],
              _lastRendered));
    }
  }

  /// Stops what [bindOverlays] started, finishes the running marker
  /// animations and takes the bubbles off the screen. The overlays stay on
  /// the map, and the scope keeps the content's bubbles for the next bind.
  void unbindOverlays() {
    for (final renderer in _renderers) {
      renderer.cancel();
    }
    _renderers.clear();
    final controller = _bound;
    if (controller == null) return;
    _bound = null;
    if (markers) {
      controller.setMarkerAnimationOverlayHost(null);
      scope.markerCollector.setUpdateHandler(null);
    }
    // Each one's onFinished shows its native marker again.
    scope.markerAnimations.finishAll();
    _infoBubbleHost?.unbind();
    _infoBubbleHost = null;
    scope.addProgress.unbind();
    scope.circleCollector.setUpdateHandler(null);
    scope.polylineCollector.setUpdateHandler(null);
    scope.polygonCollector.setUpdateHandler(null);
    scope.groundImageCollector.setUpdateHandler(null);
    scope.rasterLayerCollector.setUpdateHandler(null);
  }

  /// The gesture flags, now. Call again whenever they change.
  void applyUISettings(
          BaseMapViewController controller, MapUISettings settings) =>
      controller.applyUISettings(settings);

  /// null lifts it. Call again whenever it changes.
  void applyCameraRestriction(
          BaseMapViewController controller, CameraRestriction? restriction) =>
      controller.setCameraRestriction(restriction);

  /// The view is leaving: destroy [controller] and make the states let go of
  /// it. A state lets go only if this controller is the one attached to it.
  void destroy(BaseMapViewController controller,
      [List<MapViewState<Object?>?> states = const []]) {
    unbindOverlays();
    controller.destroy();
    for (final state in states.toSet()) {
      state?.detachController(controller);
    }
  }

  /// Takes back what the provider registered on the state for this map,
  /// leaving others' capabilities.
  void releaseServices(MutableMapServiceRegistry registry) {
    registry.remove(MarkerRenderingSupportKey);
    registry.remove(VectorStyleSupportKey);
    registry.remove(VectorStyleMutationSupportKey);
  }
}

/// One overlay's flow rendered into a controller. A newer value replaces one
/// waiting to be rendered (Kotlin's `collectLatest`); one already rendering
/// finishes first, since a Dart future cannot be cancelled.
class _OverlayRenderer {
  _OverlayRenderer(this.overlay, this.controller, this.onError, this.untouched,
      this.lastRendered) {
    _subscription = overlay.flow.stream.listen(_offer);
  }

  final MapOverlayInterface<ComponentState> overlay;
  final BaseMapViewController controller;
  final void Function(Object, StackTrace)? onError;

  /// The value before any content declared this kind: not rendered.
  final Object? untouched;
  final Map<MapOverlayInterface<ComponentState>, Object> lastRendered;
  late final StreamSubscription<Map<String, ComponentState>> _subscription;
  Map<String, ComponentState>? _next;
  bool _rendering = false;
  Future<void> _draining = Future.value();

  /// Completes when what was offered so far has been rendered.
  Future<void> get idle => _draining;
  bool _cancelled = false;

  void _offer(Map<String, ComponentState> value) {
    if (identical(value, untouched) || identical(lastRendered[overlay], value)) {
      return;
    }
    _next = value;
    if (!_rendering) _draining = _drain();
  }

  Future<void> _drain() async {
    _rendering = true;
    try {
      while (!_cancelled) {
        final value = _next;
        if (value == null) break;
        _next = null;
        lastRendered[overlay] = value;
        try {
          await overlay.render(value, controller);
        } catch (error, stack) {
          final report = onError;
          if (report == null) rethrow;
          report(error, stack);
        }
      }
    } finally {
      _rendering = false;
    }
  }

  void cancel() {
    _cancelled = true;
    _next = null;
    unawaited(_subscription.cancel());
  }
}
