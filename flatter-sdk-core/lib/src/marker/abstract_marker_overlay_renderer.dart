import 'dart:async';
import 'dart:math' as math;
import '../features/geo_point.dart';
import 'dart:ui' show Offset;
import '../projection/earth.dart';
import 'marker_animation.dart';
import 'marker_animation_overlay.dart';

import 'marker.dart';
import 'marker_draw_order.dart';
import 'marker_entity.dart';
import 'marker_overlay_renderer_interface.dart';

abstract class AbstractMarkerOverlayRenderer<ActualMarker>
    extends MarkerOverlayRendererInterface<ActualMarker> {
  MarkerDrawOrderFrame _drawOrderFrame = MarkerDrawOrderFrame.NorthUp;

  MarkerDrawOrderFrame get drawOrderFrame => _drawOrderFrame;

  double drawOrderOf(MarkerState state) =>
      MarkerDrawOrder.of(state.zIndex, state.position, frame: drawOrderFrame);

  int drawOrderIntOf(MarkerState state) =>
      MarkerDrawOrder.ofInt(state.zIndex, state.position,
          frame: drawOrderFrame);

  @override
  FutureOr<void> onDrawOrderFrameChanged(MarkerDrawOrderFrame frame,
      List<MarkerEntityInterface<ActualMarker>> entities) {
    _drawOrderFrame = frame;
    return applyDrawOrder(entities);
  }

  FutureOr<void> applyDrawOrder(
      List<MarkerEntityInterface<ActualMarker>> entities) {}

  MarkerAnimationOverlayHost? animationOverlayHost;

  /// The entity the controller holds for a marker id now, or null once the
  /// marker is gone. Set by the marker controller: the entity an overlay
  /// animation started with may have been replaced by the time it ends.
  /// Without it, that entity is used.
  MarkerEntityInterface<ActualMarker>? Function(String id)? currentEntity;

  final _active = <String, MarkerAnimationOverlayEntry>{};

  /// Overlay runs a newer run of the same marker replaced: they only report
  /// their end.
  final _replaced = <MarkerAnimationOverlayEntry>{};
  final _running = <String, Object>{};
  int get dropAnimateDuration => 300;
  int get bounceAnimateDuration => 2000;

  double zoomToMetersPerPixel(double zoom, int tileSize) =>
      Earth.CIRCUMFERENCE_METERS / (tileSize * math.pow(2, zoom));

  void setMarkerVisible(
      MarkerEntityInterface<ActualMarker> markerEntity, bool visible) {}
  FutureOr<void> setMarkerPosition(
      MarkerEntityInterface<ActualMarker> markerEntity, GeoPoint position);
  BitmapIcon? animationIcon(MarkerEntityInterface<ActualMarker> entity) => null;
  FutureOr<Offset?> animationScreenOffset(GeoPointInterface target) =>
      holder.toScreenOffset(target);
  MarkerAnimationOverlayEntry? animationEntry(String id) => _active[id];

  void cancelAnimation(String id) {
    _running.remove(id);
    if (_active.remove(id) != null) animationOverlayHost?.cancel(id);
  }

  void disposeAnimations() {
    for (final id in _active.keys.toList()) {
      cancelAnimation(id);
    }
    _replaced.clear();
    _running.clear();
    animationOverlayHost = null;
  }

  @override
  Future<void> onAnimate(MarkerEntityInterface<ActualMarker> entity) async {
    final state = entity.state;
    final animation = state.getAnimation();
    if (animation == null)
      throw ArgumentError('No animation is available: null');
    final host = animationOverlayHost;
    final icon = host == null ? null : animationIcon(entity);
    if (host != null && icon != null) {
      // A run still going is replaced, not cancelled: the host finishes it
      // when the new one starts, and it reports its end.
      _running.remove(state.id);
      _animateOnOverlay(host, entity, animation, icon);
      return;
    }
    cancelAnimation(state.id);
    if (animation == MarkerAnimation.Drop) {
      await animateMarkerDrop(entity, dropAnimateDuration);
    } else {
      await animateMarkerBounce(entity, bounceAnimateDuration);
    }
  }

  void _animateOnOverlay(
      MarkerAnimationOverlayHost host,
      MarkerEntityInterface<ActualMarker> entity,
      MarkerAnimation animation,
      BitmapIcon icon) {
    final state = entity.state;
    late final MarkerAnimationOverlayEntry entry;
    entry = MarkerAnimationOverlayEntry(
        id: state.id,
        state: state,
        icon: icon,
        animation: animation,
        durationMillis: animation == MarkerAnimation.Drop
            ? dropAnimateDuration
            : bounceAnimateDuration,
        onFinished: () {
          if (!identical(_active[state.id], entry)) {
            // A newer run of this marker owns its visibility and its
            // animation value.
            if (_replaced.remove(entry)) animateEndListener?.call(state);
            return;
          }
          _active.remove(state.id);
          final resolve = currentEntity;
          final shown = resolve == null ? entity : resolve(state.id);
          if (shown != null) setMarkerVisible(shown, true);
          if (state.getAnimation() == animation) state.animate(null);
          animateEndListener?.call(state);
        });
    final previous = _active[state.id];
    if (previous != null) _replaced.add(previous);
    _active[state.id] = entry;
    setMarkerVisible(entity, false);
    animateStartListener?.call(state);
    if (identical(_active[state.id], entry)) host.start(entry);
  }

  Future<void> animateMarkerDrop(
          MarkerEntityInterface<ActualMarker> entity, int duration) =>
      _animatePosition(entity, duration, MarkerAnimation.Drop);
  Future<void> animateMarkerBounce(
          MarkerEntityInterface<ActualMarker> entity, int duration) =>
      _animatePosition(entity, duration, MarkerAnimation.Bounce);

  Future<void> _animatePosition(MarkerEntityInterface<ActualMarker> entity,
      int duration, MarkerAnimation animation) async {
    final state = entity.state;
    final target = state.position;
    final token = Object();
    _running[state.id] = token;
    bool current() => identical(_running[state.id], token);
    final initial = state.getAnimation();
    var started = false;
    try {
      final screen = await animationScreenOffset(target);
      if (screen == null || !current()) return;
      final top = Offset(screen.dx, 0);
      started = true;
      animateStartListener?.call(state);
      final clock = Stopwatch()..start();
      while (current() && state.getAnimation() == initial) {
        final t = duration <= 0
            ? 1.0
            : math.min(1.0, clock.elapsedMilliseconds / duration);
        final start = await holder.fromScreenOffset(top);
        if (!current() || state.getAnimation() != initial) break;
        if (start != null) {
          final f =
              animation == MarkerAnimation.Drop || t == 1 ? t : _bounce(t);
          await setMarkerPosition(
              entity,
              GeoPoint.fromLatLong(
                  f * target.latitude + (1 - f) * start.latitude,
                  f * target.longitude + (1 - f) * start.longitude));
        }
        if (t >= 1) break;
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
    } finally {
      if (current()) {
        _running.remove(state.id);
        if (started) {
          if (state.getAnimation() == initial) state.animate(null);
          animateEndListener?.call(state);
        }
      }
    }
  }

  double _bounce(double t) {
    final scaled = t * 1.1226;
    final (x, height) = switch (scaled) {
      < .3535 => (scaled, 0.0),
      < .7408 => (scaled - .54719, .7),
      < .9644 => (scaled - .8526, .9),
      _ => (scaled - 1.0435, .95),
    };
    return 8 * x * x + height;
  }
}
