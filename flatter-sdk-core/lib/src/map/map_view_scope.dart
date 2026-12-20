import 'dart:async';

import '../circle/circle.dart';
import '../circle/circle_overlay.dart';
import '../circle/circle_tiling_options.dart';
import '../controller/overlay_kind.dart';
import '../groundimage/ground_image_overlay.dart';
import '../info/info_bubble_entry.dart';
import '../internal_map_conductor_api.dart';
import '../marker/marker_animation_store.dart';
import '../marker/marker_collector.dart';
import '../marker/marker_overlay.dart';
import '../overlay_collector.dart';
import '../polygon/polygon_overlay.dart';
import '../polyline/polyline_overlay.dart';
import '../polyline/polyline_tiling_options.dart';
import '../raster/raster_layer_overlay.dart';
import 'add_progress_host.dart';
import 'map_view_binder.dart' show MapViewBinder;
import 'map_view_state.dart';
import '../controller/base_map_view_controller.dart';
import '../groundimage/ground_image.dart';
import '../marker/marker.dart';
import '../polygon/polygon.dart';
import '../polyline/polyline.dart';
import '../raster/raster_layer.dart';
import '../rectangle/rectangle.dart';
import 'map_service_registry.dart';

/// What one map collects from its `content`: a collector per overlay kind
/// and the tiling options, plus [buildRegistry] to render them. The Flutter
/// counterpart of android-sdk-core's `MapViewScope`; ios-sdk-core and
/// js-sdk-core have the same class (MapConductor/parity manifest).
///
/// Compose collects overlays through composition; Flutter has no composition
/// inside a native map, so a provider's map view runs `content` against its
/// scope (a subclass of this one) on every rebuild, and [MapViewBinder.applyContent]
/// hands what that run declared to the collectors. Extension packages add to
/// it through [contribute], usually from an extension method that reads like
/// the Kotlin composable (`scope.markerClusterGroup(...)` for
/// `MarkerClusterGroup(...)`).
class MapViewScope {
  MapViewScope();

  static const _updateDebounce = Duration(milliseconds: 5);

  final MarkerCollector markerCollector = MarkerCollector();
  final OverlayCollector<PolylineState> polylineCollector =
      OverlayCollector<PolylineState>(updateDebounce: _updateDebounce);
  final OverlayCollector<CircleState> circleCollector =
      OverlayCollector<CircleState>(updateDebounce: _updateDebounce);
  final OverlayCollector<PolygonState> polygonCollector =
      OverlayCollector<PolygonState>(updateDebounce: _updateDebounce);
  final OverlayCollector<GroundImageState> groundImageCollector =
      OverlayCollector<GroundImageState>(updateDebounce: _updateDebounce);
  final OverlayCollector<RasterLayerState> rasterLayerCollector =
      OverlayCollector<RasterLayerState>(updateDebounce: _updateDebounce);

  /// The marker animations running on this map (android's
  /// `markerAnimationFlow`). The widget layer's `MarkerAnimationLayer` shows
  /// them.
  final MarkerAnimationStore markerAnimations = MarkerAnimationStore();

  /// The content's bubbles, as [MapViewBinder.applyContent] last handed them
  /// (android's `bubbleFlow`). The widget layer's `InfoBubbleLayer` shows
  /// them.
  List<InfoBubbleEntry> infoBubbles = const [];

  /// The trackers of the bulk declarations given onAddStart / onAddProgress /
  /// onAddEnd. [MapViewBinder.applyContent] hands it each run's.
  @InternalMapConductorApi()
  final AddProgressHost addProgress = AddProgressHost();

  /// This map's polyline tiling; null keeps the provider's default.
  PolylineTilingOptions? polylineTilingOptions;

  /// This map's circle tiling; null keeps the provider's default.
  CircleTilingOptions? circleTilingOptions;

  /// What the current run of `content` declared. [MapViewBinder.applyContent]
  /// empties it before the run and hands it to the collectors after.
  @InternalMapConductorApi()
  final MapContentDeclarations declared = MapContentDeclarations();

  void marker(MarkerState state) => declared.markers.add(state);

  /// Many markers in one declaration: android's `Markers(states, ...)`.
  /// [onAddStart], [onAddProgress] and [onAddEnd] say how far the map is
  /// with putting them on it ([AddProgressTracker]); [progressKey] tells this
  /// declaration apart from the other `markers` of the same `content` when
  /// they are not always declared in the same order.
  void markers(
    Iterable<MarkerState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      declared.markers.addAll(declared.progress(OverlayKind.Marker, states,
          AddProgressCallbacks(
              onAddStart: onAddStart,
              onAddProgress: onAddProgress,
              onAddEnd: onAddEnd),
          progressKey));
  void polyline(PolylineState state) => declared.polylines.add(state);

  /// Many polylines in one declaration; the callbacks as for [markers].
  void polylines(
    Iterable<PolylineState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      declared.polylines.addAll(declared.progress(OverlayKind.Polyline, states,
          AddProgressCallbacks(
              onAddStart: onAddStart,
              onAddProgress: onAddProgress,
              onAddEnd: onAddEnd),
          progressKey));
  void polygon(PolygonState state) => declared.polygons.add(state);

  /// Many polygons in one declaration; the callbacks as for [markers].
  void polygons(
    Iterable<PolygonState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      declared.polygons.addAll(declared.progress(OverlayKind.Polygon, states,
          AddProgressCallbacks(
              onAddStart: onAddStart,
              onAddProgress: onAddProgress,
              onAddEnd: onAddEnd),
          progressKey));
  void circle(CircleState state) => declared.circles.add(state);

  /// Many circles in one declaration; the callbacks as for [markers].
  void circles(
    Iterable<CircleState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      declared.circles.addAll(declared.progress(OverlayKind.Circle, states,
          AddProgressCallbacks(
              onAddStart: onAddStart,
              onAddProgress: onAddProgress,
              onAddEnd: onAddEnd),
          progressKey));
  void groundImage(GroundImageState state) => declared.groundImages.add(state);
  void groundImages(Iterable<GroundImageState> states) =>
      declared.groundImages.addAll(states);
  void rasterLayer(RasterLayerState state) => declared.rasterLayers.add(state);
  void rasterLayers(Iterable<RasterLayerState> states) =>
      declared.rasterLayers.addAll(states);
  void rectangle(RectangleState state) => polygon(state.polygon);

  /// Many rectangles in one declaration; the callbacks as for [markers]
  /// (counted as polygons).
  void rectangles(
    Iterable<RectangleState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      polygons(states.map((state) => state.polygon),
          onAddStart: onAddStart,
          onAddProgress: onAddProgress,
          onAddEnd: onAddEnd,
          progressKey: progressKey);

  /// Declares a bubble for this run of `content`. The widget layer's
  /// `scope.infoBubble(...)` builds the entry; a bubble with the id of one
  /// declared before in the same run replaces it.
  void declareInfoBubble(InfoBubbleEntry entry) =>
      declared.infoBubbles.add(entry);

  /// Declares a [MapContentContribution] for this run of `content`.
  ///
  /// A contribution keeps a live [MapContentEffect] while it is declared on
  /// consecutive runs (matched by [MapContentContribution.identityIn]); the
  /// effect is disposed when a run no longer declares it, or when the map is
  /// disposed. This is what Compose's `remember` / `LaunchedEffect` /
  /// `DisposableEffect` give a composable inside `MapView { … }`.
  void contribute(MapContentContribution contribution) =>
      declared.contributions.add(contribution);

  /// One overlay per collector, rendering it into a controller (android's
  /// `buildRegistry`).
  MapOverlayRegistry buildRegistry() => MapOverlayRegistry()
    ..register(MarkerOverlay(markerCollector.flow))
    ..register(
        CircleOverlay(circleCollector.flow, tilingOptions: () => circleTilingOptions))
    ..register(PolylineOverlay(polylineCollector.flow,
        tilingOptions: () => polylineTilingOptions))
    ..register(PolygonOverlay(polygonCollector.flow))
    ..register(GroundImageOverlay(groundImageCollector.flow))
    ..register(RasterLayerOverlay(rasterLayerCollector.flow));

  /// The map view is gone: stop every collector.
  Future<void> dispose() async {
    await Future.wait([
      markerCollector.dispose(),
      polylineCollector.dispose(),
      circleCollector.dispose(),
      polygonCollector.dispose(),
      groundImageCollector.dispose(),
      rasterLayerCollector.dispose(),
    ]);
    markerAnimations.dispose();
    addProgress.dispose();
  }
}

/// The overlays and contributions one run of `content` declared, in order.
@InternalMapConductorApi()
class MapContentDeclarations {
  final markers = <MarkerState>[];
  final polylines = <PolylineState>[];
  final polygons = <PolygonState>[];
  final circles = <CircleState>[];
  final groundImages = <GroundImageState>[];
  final rasterLayers = <RasterLayerState>[];
  final infoBubbles = <InfoBubbleEntry>[];
  final contributions = <MapContentContribution>[];

  /// The bulk declarations given add-progress callbacks, in order.
  final addProgress = <AddProgressRequest>[];

  /// [states] as a list, recorded in [addProgress] when [callbacks] are
  /// wanted.
  List<S> progress<S extends ComponentState>(OverlayKind kind,
      Iterable<S> states, AddProgressCallbacks callbacks, Object? key) {
    final list = List<S>.of(states);
    if (callbacks.wanted) {
      addProgress.add(AddProgressRequest(
          kind: kind, states: list, callbacks: callbacks, key: key));
    }
    return list;
  }

  void clear() {
    markers.clear();
    polylines.clear();
    polygons.clear();
    circles.clear();
    groundImages.clear();
    rasterLayers.clear();
    infoBubbles.clear();
    contributions.clear();
    addProgress.clear();
  }
}

/// A [MapViewScope] that forwards every declaration to [parent]. Extension
/// packages extend it to redirect some declarations: Kotlin's
/// `CompositionLocalProvider(LocalMarkerCollector provides …)` around a
/// group's content is an override of [marker] / [markers] here.
class ForwardingMapViewScope implements MapViewScope {
  const ForwardingMapViewScope(this.parent);

  final MapViewScope parent;

  @override
  MarkerCollector get markerCollector => parent.markerCollector;
  @override
  OverlayCollector<PolylineState> get polylineCollector =>
      parent.polylineCollector;
  @override
  OverlayCollector<CircleState> get circleCollector => parent.circleCollector;
  @override
  OverlayCollector<PolygonState> get polygonCollector =>
      parent.polygonCollector;
  @override
  OverlayCollector<GroundImageState> get groundImageCollector =>
      parent.groundImageCollector;
  @override
  OverlayCollector<RasterLayerState> get rasterLayerCollector =>
      parent.rasterLayerCollector;
  @override
  MarkerAnimationStore get markerAnimations => parent.markerAnimations;
  @override
  AddProgressHost get addProgress => parent.addProgress;
  @override
  List<InfoBubbleEntry> get infoBubbles => parent.infoBubbles;
  @override
  set infoBubbles(List<InfoBubbleEntry> value) => parent.infoBubbles = value;
  @override
  PolylineTilingOptions? get polylineTilingOptions =>
      parent.polylineTilingOptions;
  @override
  set polylineTilingOptions(PolylineTilingOptions? value) =>
      parent.polylineTilingOptions = value;
  @override
  CircleTilingOptions? get circleTilingOptions => parent.circleTilingOptions;
  @override
  set circleTilingOptions(CircleTilingOptions? value) =>
      parent.circleTilingOptions = value;
  @override
  MapContentDeclarations get declared => parent.declared;
  @override
  MapOverlayRegistry buildRegistry() => parent.buildRegistry();
  @override
  Future<void> dispose() async {}

  @override
  void marker(MarkerState state) => parent.marker(state);
  @override
  void markers(
    Iterable<MarkerState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      parent.markers(states,
          onAddStart: onAddStart,
          onAddProgress: onAddProgress,
          onAddEnd: onAddEnd,
          progressKey: progressKey);
  @override
  void polyline(PolylineState state) => parent.polyline(state);
  @override
  void polylines(
    Iterable<PolylineState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      parent.polylines(states,
          onAddStart: onAddStart,
          onAddProgress: onAddProgress,
          onAddEnd: onAddEnd,
          progressKey: progressKey);
  @override
  void polygon(PolygonState state) => parent.polygon(state);
  @override
  void polygons(
    Iterable<PolygonState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      parent.polygons(states,
          onAddStart: onAddStart,
          onAddProgress: onAddProgress,
          onAddEnd: onAddEnd,
          progressKey: progressKey);
  @override
  void circle(CircleState state) => parent.circle(state);
  @override
  void circles(
    Iterable<CircleState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      parent.circles(states,
          onAddStart: onAddStart,
          onAddProgress: onAddProgress,
          onAddEnd: onAddEnd,
          progressKey: progressKey);
  @override
  void groundImage(GroundImageState state) => parent.groundImage(state);
  @override
  void groundImages(Iterable<GroundImageState> states) =>
      parent.groundImages(states);
  @override
  void rasterLayer(RasterLayerState state) => parent.rasterLayer(state);
  @override
  void rasterLayers(Iterable<RasterLayerState> states) =>
      parent.rasterLayers(states);
  @override
  void rectangle(RectangleState state) => parent.rectangle(state);
  @override
  void rectangles(
    Iterable<RectangleState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      parent.rectangles(states,
          onAddStart: onAddStart,
          onAddProgress: onAddProgress,
          onAddEnd: onAddEnd,
          progressKey: progressKey);
  @override
  void declareInfoBubble(InfoBubbleEntry entry) =>
      parent.declareInfoBubble(entry);
  @override
  void contribute(MapContentContribution contribution) =>
      parent.contribute(contribution);
}

/// A declaration with a lifetime, made inside a map's `content`.
///
/// Each run of `content` creates new contribution objects; the
/// [MapContentHost] matches them with the previous run by identity and hands
/// the latest one to the live [MapContentEffect] through
/// [MapContentEffect.update].
abstract class MapContentContribution {
  const MapContentContribution({this.key});

  /// Explicit identity, like Compose's `key(...)`. When null the identity is
  /// positional: the n-th contribution of this type in a run is the same
  /// contribution as the n-th one of the previous run, which is how Compose
  /// remembers a call site that is always reached.
  final Object? key;

  /// The identity used to match this contribution across runs. [index] is
  /// the position among contributions of the same runtime type in this run.
  Object identityIn(int index) => (runtimeType, key ?? index);

  /// Starts the live part. Called once, when a run first declares this
  /// identity; [MapContentEffect.update] follows with this contribution.
  MapContentEffect createEffect(MapContentContext context);
}

/// The live part of a [MapContentContribution], kept while it is declared.
abstract class MapContentEffect {
  /// The latest declaration. Called on every run of `content` that declares
  /// this effect's identity, the first one included. Must not wait for map
  /// work that can itself wait for a recomposition.
  void update(covariant MapContentContribution contribution) {}

  /// Adds what this effect currently shows to the map's overlays. Called
  /// after [update] on every run, and again after [MapContentContext.invalidate].
  /// The android-sdk counterpart is a composable adding states to the
  /// parent's `LocalPolylineCollector` / `LocalPolygonCollector`.
  void emit(MapViewScope scope) {}

  /// The contribution left `content`, or the map is going away.
  FutureOr<void> dispose();
}

/// What a [MapContentEffect] can reach: Compose's `LocalMapViewController`
/// and `LocalMapServiceRegistry`, plus a way to ask for recomposition.
class MapContentContext {
  MapContentContext({
    required this.controller,
    required this.serviceRegistry,
    required Future<void> Function() invalidate,
  }) : _invalidate = invalidate;

  final BaseMapViewController controller;
  final MapServiceRegistry serviceRegistry;
  final Future<void> Function() _invalidate;

  /// Runs `content` again so that [MapContentEffect.emit] reaches the map;
  /// what a snapshot state read in composition triggers in Compose. The
  /// future completes once that run is applied.
  Future<void> invalidate() => _invalidate();
}

/// Keeps the [MapContentEffect]s of one map across runs of its `content`.
///
/// A provider's map view owns one per map controller and calls [reconcile]
/// with the contributions each run declared, then [emit] into the same scope
/// before applying it. [dispose] ends every effect.
class MapContentHost {
  MapContentHost({
    required BaseMapViewController controller,
    required MapServiceRegistry serviceRegistry,
    required Future<void> Function() recompose,
  }) : context = MapContentContext(
          controller: controller,
          serviceRegistry: serviceRegistry,
          invalidate: recompose,
        );

  final MapContentContext context;
  final _effects = <Object, MapContentEffect>{};
  bool _disposed = false;

  /// The identities currently alive, in declaration order.
  Iterable<Object> get identities => _effects.keys;

  /// Matches [declared] with the effects of the previous run: new identities
  /// get an effect, kept ones receive the new declaration, missing ones are
  /// disposed.
  Future<void> reconcile(List<MapContentContribution> declared) async {
    if (_disposed) return;
    final counts = <Type, int>{};
    final next = <Object, MapContentContribution>{};
    for (final contribution in declared) {
      final type = contribution.runtimeType;
      final index = counts[type] ?? 0;
      counts[type] = index + 1;
      final identity = contribution.identityIn(index);
      if (next.containsKey(identity)) {
        throw StateError('Duplicate map content key: $identity');
      }
      next[identity] = contribution;
    }
    final removed = [
      for (final entry in _effects.entries)
        if (!next.containsKey(entry.key)) entry,
    ];
    for (final entry in removed) {
      _effects.remove(entry.key);
    }
    final ordered = <Object, MapContentEffect>{};
    for (final entry in next.entries) {
      final effect = _effects[entry.key] ??
          entry.value.createEffect(context);
      ordered[entry.key] = effect;
      effect.update(entry.value);
    }
    _effects
      ..clear()
      ..addAll(ordered);
    for (final entry in removed) {
      await entry.value.dispose();
    }
  }

  /// Lets every live effect add its overlays to [scope].
  void emit(MapViewScope scope) {
    if (_disposed) return;
    for (final effect in _effects.values) {
      effect.emit(scope);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final effects = _effects.values.toList();
    _effects.clear();
    for (final effect in effects) {
      await effect.dispose();
    }
  }
}
