import 'dart:async';

import '../circle/circle.dart';
import '../controller/base_map_view_controller.dart';
import '../groundimage/ground_image.dart';
import '../marker/marker.dart';
import '../polygon/polygon.dart';
import '../polyline/polyline.dart';
import '../raster/raster_layer.dart';
import '../rectangle/rectangle.dart';
import 'map_service_registry.dart';

/// What a map's `content` declares: the Flutter counterpart of
/// android-sdk-compose's `MapViewScope`.
///
/// Compose collects overlays through composition; Flutter has no composition
/// inside a native map, so a provider's map view runs `content` with an
/// implementation of this scope on every rebuild and applies the complete
/// snapshot. Extension packages add to it through [contribute], usually from
/// an extension method that reads like the Kotlin composable
/// (`scope.markerClusterGroup(...)` for `MarkerClusterGroup(...)`).
abstract interface class MapViewScope {
  void marker(MarkerState state);
  void markers(Iterable<MarkerState> states);
  void polyline(PolylineState state);
  void polylines(Iterable<PolylineState> states);
  void polygon(PolygonState state);
  void polygons(Iterable<PolygonState> states);
  void circle(CircleState state);
  void circles(Iterable<CircleState> states);
  void groundImage(GroundImageState state);
  void groundImages(Iterable<GroundImageState> states);
  void rasterLayer(RasterLayerState state);
  void rasterLayers(Iterable<RasterLayerState> states);
  void rectangle(RectangleState state);
  void rectangles(Iterable<RectangleState> states);

  /// Declares a [MapContentContribution] for this run of `content`.
  ///
  /// A contribution keeps a live [MapContentEffect] while it is declared on
  /// consecutive runs (matched by [MapContentContribution.identityIn]); the
  /// effect is disposed when a run no longer declares it, or when the map is
  /// disposed. This is what Compose's `remember` / `LaunchedEffect` /
  /// `DisposableEffect` give a composable inside `MapView { … }`.
  void contribute(MapContentContribution contribution);
}

/// A [MapViewScope] that forwards every declaration to [parent]. Extension
/// packages extend it to redirect some declarations: Kotlin's
/// `CompositionLocalProvider(LocalMarkerCollector provides …)` around a
/// group's content is an override of [marker] / [markers] here.
class ForwardingMapViewScope implements MapViewScope {
  const ForwardingMapViewScope(this.parent);

  final MapViewScope parent;

  @override
  void marker(MarkerState state) => parent.marker(state);
  @override
  void markers(Iterable<MarkerState> states) => parent.markers(states);
  @override
  void polyline(PolylineState state) => parent.polyline(state);
  @override
  void polylines(Iterable<PolylineState> states) => parent.polylines(states);
  @override
  void polygon(PolygonState state) => parent.polygon(state);
  @override
  void polygons(Iterable<PolygonState> states) => parent.polygons(states);
  @override
  void circle(CircleState state) => parent.circle(state);
  @override
  void circles(Iterable<CircleState> states) => parent.circles(states);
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
  void rectangles(Iterable<RectangleState> states) => parent.rectangles(states);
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
